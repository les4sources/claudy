module Finance
  # Décomptes mensuels — émission, envoi, relances (issue #160).
  #
  # Tout est explicite : aucune émission, aucun envoi, aucune relance ne part
  # d'un job de fond. L'ActiveJob de l'app est en adaptateur `async` (un job
  # posé en file disparaît au redémarrage) et, sur un sujet aussi social qu'une
  # dette entre voisins, un automatisme silencieux serait de toute façon une
  # mauvaise idée.
  #
  # Écran React ; les données viennent de `AccountStatements::PageProps`.
  class StatementsController < ::InertiaController
    include AccountsReactScreen

    before_action :get_statement, only: [:send_email, :remind, :mark_settled, :regenerate, :cancel]

    def index
      month = parsed_month
      month_over = Date.current > month.end_of_month
      include_zero = params[:include_zero] == "1"
      statements = AccountStatement.for_month(month).includes(:member_account).to_a
      candidates = candidates_for(statements, include_zero: include_zero)

      render inertia: AccountStatements::PageProps.new(view: helpers).index(
        month: month, statements: statements, candidates: candidates, month_over: month_over, include_zero: include_zero,
        # Utile seulement quand on peut émettre : avant la fin du mois, le bar
        # manque partout, c'est normal.
        bar_missing: month_over ? candidates.select { |a| Finance::IssueStatement.bar_missing?(a, month) }.to_set(&:id) : Set.new
      )
    end

    def issue
      @month = parsed_month
      issued = []
      refused = []

      Array(params[:member_account_ids]).each do |id|
        account = MemberAccount.find(id)
        begin
          issued << Finance::IssueStatement.new(member_account: account, month: @month,
                                                whodunnit: current_user&.email).run!
        rescue Finance::IssueStatement::Refused => e
          refused << "#{account.name} : #{e.message}"
        end
      end

      notice = "#{issued.compact.size} décompte(s) émis."
      flash[:alert] = refused.join(" · ") if refused.any?
      redirect_to finance_statements_path(month: @month.strftime("%Y-%m")), notice: notice
    end

    # Un décompte émis trop tôt, que personne n'a encore reçu : on le reprend
    # avec tout ce que le grand livre porte aujourd'hui sur le mois.
    def regenerate
      result = Finance::RegenerateStatement.new(statement: @statement, whodunnit: current_user&.email).run!
      nouveau = result.statement
      redirect_to finance_statements_path(month: @statement.period_month.strftime("%Y-%m")),
                  notice: "Décompte de #{@statement.member_account.name} régénéré : " \
                          "#{money(result.previous[:closing_balance_cents])} → #{money(nouveau.closing_balance_cents)}."
    rescue Finance::IssueStatement::Refused => e
      redirect_to finance_statements_path(month: @statement.period_month.strftime("%Y-%m")), alert: e.message
    end

    def cancel
      Finance::RegenerateStatement.new(statement: @statement, whodunnit: current_user&.email, reissue: false).run!
      redirect_to finance_statements_path(month: @statement.period_month.strftime("%Y-%m")),
                  notice: "Décompte de #{@statement.member_account.name} annulé : ses lignes sont déverrouillées."
    rescue Finance::IssueStatement::Refused => e
      redirect_to finance_statements_path(month: @statement.period_month.strftime("%Y-%m")), alert: e.message
    end

    def send_email
      if recipient_missing?
        return redirect_back fallback_location: finance_statements_path,
                             alert: "Ce compte n'a pas d'email de contact — ajoute-le sur la fiche."
      end

      FinanceStatementMailer.statement(@statement).deliver_now
      @statement.update!(status: "sent", sent_at: Time.current)

      redirect_back fallback_location: finance_statements_path,
                    notice: "Décompte envoyé à #{@statement.member_account.name}."
    end

    def remind
      if recipient_missing?
        return redirect_back fallback_location: finance_statements_path,
                             alert: "Ce compte n'a pas d'email de contact."
      end

      FinanceStatementMailer.reminder(@statement).deliver_now
      @statement.update!(reminders_count: @statement.reminders_count + 1, last_reminder_at: Time.current)

      redirect_back fallback_location: finance_statements_path,
                    notice: "Relance envoyée (#{@statement.reminders_count}e)."
    end

    # Marquer réglé ENCAISSE. Le statut n'est pas un drapeau qu'on pose à la
    # main : il découle d'un règlement enregistré, sinon l'écran affirme « Réglé »
    # pendant que le grand livre réclame toujours la somme — et le sourcier se
    # fait re-facturer le mois suivant ce que l'application dit déjà payé.
    def mark_settled
      encaisse = settle_statement

      case encaisse
      when :already_settled
        redirect_back fallback_location: finance_statements_path,
                      alert: "Ce décompte est déjà réglé — aucun second règlement enregistré."
      when 0
        redirect_back fallback_location: finance_statements_path,
                      notice: "Décompte marqué réglé — il n'y avait plus rien à encaisser."
      else
        redirect_back fallback_location: finance_statements_path,
                      notice: "Règlement de #{helpers.number_to_currency(encaisse / 100.0, unit: '€', format: '%n %u')} " \
                              "enregistré, décompte réglé."
      end
    end

    private

    # Les comptes actifs sans décompte ce mois-ci, au solde NON NUL sauf demande
    # explicite. Envoyer « tu dois 0,00 € » à quinze personnes chaque mois est le
    # meilleur moyen de faire ignorer le décompte de celui qui doit vraiment
    # quelque chose.
    def candidates_for(statements, include_zero:)
      accounts = MemberAccount.ordered.where(active: true).where.not(id: statements.map(&:member_account_id)).to_a
      include_zero ? accounts : accounts.reject { |account| account.balance_cents.zero? }
    end

    # Le verrou est sur le décompte et le re-test est DANS la transaction : deux
    # clics simultanés sur le même bouton passeraient sinon tous les deux le test
    # de statut et encaisseraient deux fois. Retourne le montant encaissé, 0 s'il
    # n'y avait rien à prendre, `:already_settled` si un autre l'a fait avant.
    def settle_statement
      AccountStatement.transaction do
        @statement.lock!
        next :already_settled if @statement.status == "settled"

        # Plafonné par le solde réel : si le sourcier a déjà payé une partie
        # depuis l'émission, on n'encaisse pas la différence une seconde fois.
        amount_cents = [@statement.closing_balance_cents, @statement.member_account.balance_cents].min
        amount_cents = 0 if amount_cents.negative?

        if amount_cents.positive?
          Finance::RecordSettlement.new(
            member_account: @statement.member_account,
            amount_cents: amount_cents,
            received_on: Date.current,
            reference: "Décompte #{@statement.period_month.strftime('%m/%Y')}",
            # Le raccourci ne demande ni date ni moyen : on l'écrit dans la note
            # plutôt que d'affirmer un virement bancaire qui fausserait la
            # réconciliation de caisse. Le formulaire du compte reste la voie
            # précise quand le moyen compte.
            notes: "Encaissement déclaré depuis l'écran des décomptes — moyen et date non précisés.",
            whodunnit: current_user&.email
          ).run!
        end

        @statement.update!(status: "settled")
        amount_cents
      end
    end

    def get_statement
      @statement = AccountStatement.find(params[:id])
    end

    def recipient_missing?
      account = @statement.member_account
      account.contact_email.blank? && account.human&.email.blank?
    end

    def parsed_month
      raw = params[:month].presence
      raw ? Date.parse("#{raw}-01") : Date.current.beginning_of_month
    rescue Date::Error
      Date.current.beginning_of_month
    end

    def money(cents) = helpers.number_to_currency(cents / 100.0)
  end
end
