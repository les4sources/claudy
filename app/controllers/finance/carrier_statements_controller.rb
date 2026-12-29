module Finance
  # Les relevés de rémunération des porteurs d'activité (epic #244, phase 3).
  #
  # Deux gestes, et l'ordre compte : GÉNÉRER produit un brouillon qu'on relit,
  # ÉMETTRE en fait un document — figé, comptabilisé, envoyé. Le second est
  # irréversible, d'où le premier. Même forme que les relevés de reversement.
  #
  # Écrans React : `Bookkeeping::CarrierStatementProps`.
  class CarrierStatementsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_statement, only: %i[show issue pay repost reopen link_invoice destroy]

    # Par porteur : ce qui a été tenu et pas encore relevé, et ses relevés.
    def index
      rows = carriers.map do |human|
        { human: human, selection: CarrierStatements::Selection.new(human: human),
          statements: CarrierStatement.where(human: human).recent_first.to_a }
      end
      rows.reject! { |row| row[:selection].bookings.empty? && row[:statements].empty? }
      render inertia: props.index(rows, period: CarrierStatements::Generate.default_period).merge(guide: guide_props)
    end

    def show
      render inertia: props.sheet(@statement, candidates: candidate_entries).merge(guide: guide_props)
    end

    # Solder le relevé par une ligne bancaire sortante déjà passée (epic #244,
    # phase 3). Le relevé de Manon (octobre 2026) était déjà réglé par deux de
    # ses factures, payées en juin et juillet : sans ce geste, il restait dans
    # « À payer » pour toujours, prêt à être payé une seconde fois.
    def pay
      entry = CashEntry.find(params[:cash_entry_id])
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      Finance::RecordCarrierStatementPayment.new(
        carrier_statement: @statement, cash_entry: entry, amount_cents: montant,
        whodunnit: current_user&.email
      ).run!

      redirect_to finance_carrier_statement_path(@statement),
                  notice: "Ligne du #{long_date(entry.entry_date)} rapprochée de ce relevé."
    rescue ActiveRecord::RecordNotFound
      redirect_to finance_carrier_statement_path(@statement), alert: "Choisis la ligne bancaire qui paie ce relevé."
    rescue Finance::RecordCarrierStatementPayment::NotPayable,
           Finance::RecordCarrierStatementPayment::TooMuch,
           Finance::RecordCarrierStatementPayment::WrongDirection,
           Finance::RecordCarrierStatementPayment::MissingAccount,
           Accounting::PostCashEntry::NotFullyAllocated,
           ActiveRecord::RecordInvalid => e
      redirect_to finance_carrier_statement_path(@statement), alert: e.message
    end

    # Le porteur est payé par un autre tiers depuis l'émission (Steph, payée
    # via la SPRL comme Olivier, Seb et Magali) : contre-passer et repasser.
    def repost
      @statement = CarrierStatements::Repost.new(statement: @statement, whodunnit: current_user&.email).run!
      redirect_to finance_carrier_statement_path(@statement),
                  notice: "Relevé repassé au nom de #{@statement.payee_name}."
    rescue CarrierStatements::Repost::Refused,
           Accounting::PostCarrierStatement::MissingAccount,
           Accounting::PostCarrierStatement::NothingToPost,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      redirect_to finance_carrier_statement_path(@statement), alert: e.message
    end

    # Rouvrir en brouillon pour corriger (Michael, 2026-11-12) : l'écriture est
    # contre-passée, les lignes se corrigent ou se retirent, puis on réémet.
    def reopen
      @statement = CarrierStatements::Reopen.new(statement: @statement, reason: params[:reason],
                                                 whodunnit: current_user&.email).run!
      redirect_to finance_carrier_statement_path(@statement),
                  notice: "Relevé rouvert en brouillon. Corrige ses lignes, puis réémets-le."
    rescue CarrierStatements::Reopen::Refused,
           Accounting::ReverseEntry::AlreadyReversed,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      redirect_to finance_carrier_statement_path(@statement), alert: e.message
    end

    # « Déjà facturé » (Michael, 2026-12-29) : une facture du tiers payé comprend
    # déjà ces prestations, le relevé ne fait plus ni charge ni dette.
    def link_invoice
      invoice = PurchaseInvoice.find_by(id: params[:purchase_invoice_id])
      CarrierStatements::LinkInvoice.new(statement: @statement, purchase_invoice: invoice, whodunnit: current_user&.email).run!
      redirect_to finance_carrier_statement_path(@statement),
                  notice: "Relevé compris dans la facture #{invoice.reference} : rien à payer en plus."
    rescue CarrierStatements::LinkInvoice::Refused,
           Accounting::ReverseEntry::AlreadyReversed,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      redirect_to finance_carrier_statement_path(@statement), alert: e.message
    end

    def create
      human = Human.find(params[:human_id])
      service = CarrierStatements::Generate.new(
        human: human,
        period_from: parsed_date(params[:period_from]),
        period_to: parsed_date(params[:period_to]),
        whodunnit: current_user&.email
      )

      if service.run
        redirect_to finance_carrier_statement_path(service.statement),
                    notice: "Relevé généré en brouillon : relis-le avant de l'émettre."
      else
        redirect_to finance_carrier_statements_path,
                    alert: service.error_message(default: "Génération impossible.")
      end
    end

    def issue
      service = CarrierStatements::Issue.new(statement: @statement, whodunnit: current_user&.email)

      if service.run
        notice = if @statement.reload.sent_at.present?
                   "Relevé émis et envoyé à #{@statement.recipient_email}."
                 else
                   "Relevé émis. Ce porteur n'a pas d'adresse email : partage le lien de la page à la main."
                 end
        redirect_to finance_carrier_statement_path(@statement), notice: notice
      else
        redirect_to finance_carrier_statement_path(@statement),
                    alert: service.error_message(default: "Émission impossible.")
      end
    end

    # On ne supprime QUE des brouillons : un relevé émis est comptabilisé, il se
    # corrige par contre-passation, pas en disparaissant.
    def destroy
      if @statement.invoiced?
        return redirect_to finance_carrier_statement_path(@statement),
                           alert: "Ce relevé est lié à une facture : rouvre-le d'abord en brouillon."
      end
      unless @statement.draft?
        return redirect_to finance_carrier_statement_path(@statement),
                           alert: "Un relevé émis ne se supprime pas : passe par une contre-passation."
      end

      # Les lignes partent POUR DE BON, pas en soft-delete : l'index unique sur
      # `experience_booking_id` est inconditionnel, une ligne fantôme
      # interdirait de jamais relever à nouveau ces prestations.
      CarrierStatement.transaction do
        @statement.carrier_statement_lines.destroy_all
        @statement.soft_delete!(validate: false)
      end
      redirect_to finance_carrier_statements_path,
                  notice: "Brouillon supprimé : ses prestations redeviennent disponibles."
    end

    private

    def props = Bookkeeping::CarrierStatementProps.new(view: helpers)

    def get_statement
      @statement = CarrierStatement.find(params[:id])
    end

    # Les lignes sortantes encore ouvertes depuis le début de la période : un
    # porteur qui facture peut être payé avant que le relevé n'existe. La liste
    # est cherchable (nom, communication), d'où une borne large.
    def candidate_entries
      return [] unless @statement.issued? && @statement.remaining_cents.positive?

      CashEntry.outgoing.pending.where(entry_date: @statement.period_from..)
               .includes(:cash_account).ordered.limit(500)
    end

    # Les humains qui portent une activité ou en ont tenu une prestation. On ne
    # liste pas tout le collectif : l'écran répond à « qui dois-je payer », pas
    # « qui existe ».
    def carriers
      ExperienceBooking.carriers.order(:name)
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end
  end
end
