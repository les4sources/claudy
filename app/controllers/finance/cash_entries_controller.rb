module Finance
  # Le journal de trésorerie (issue #179).
  #
  # L'écran « À affecter » est le cœur du dispositif : son compteur doit pouvoir
  # tomber à zéro à la fin d'un mois. C'est le seul indicateur qui dit, en un
  # coup d'œil, si la comptabilité est à jour — et il remplace des heures de
  # rapprochement annuel par un geste mensuel.
  class CashEntriesController < Finance::AccountingBaseController
    include Finance::UnallocatedQueue

    before_action :get_entry,
                  only: [:show, :edit, :update, :post_entry, :unpost, :exclude, :ventilate, :payout,
                         :pay_invoice, :pay_expense_report, :pay_carrier_statement, :pay_consignment_report,
                         :reconcile_payout, :collect_sales_invoice,
                         :settle, :suggestion, :stays, :detail]
    breadcrumb "Trésorerie", :finance_cash_entries_path, match: :exact

    # Le journal se lit, il ne se travaille pas ligne à ligne. Ses pages étaient
    # deux fois plus longues que celles de la file « À affecter » ; la file est
    # passée à la même longueur quand elle a cessé de se recharger à chaque geste.
    JOURNAL_PAR_PAGE = 50

    def index
      @accounts = CashAccount.ordered
      @account = CashAccount.find_by(id: params[:cash_account_id])
      @status = params[:status].presence
      @from = parsed_date(params[:from]) || Date.current.beginning_of_year
      @to = parsed_date(params[:to]) || Date.current.end_of_year

      @query = params[:q].to_s.strip
      # La recherche par montant (Michael, 2026-10-19) : on retrouve souvent
      # une ligne par la somme qu'on a sous les yeux — un relevé, une facture.
      # Elle se lit en valeur absolue, comme la fourchette de la file : 45,90
      # trouve l'entrée comme la sortie.
      @amount = params[:amount].to_s.strip
      @amount_cents = CashEntry.searched_amount_cents(@amount)

      scope = CashEntry.ordered.in_period(@from, @to).includes(:cash_account, :cash_allocations)
      scope = scope.where(cash_account_id: @account.id) if @account
      scope = scope.where(status: @status) if @status
      scope = scope.matching(@query) if @query.present?
      scope = scope.amount_between(@amount_cents, @amount_cents) if @amount_cents

      # Le journal se PAGINE (Michael, 2026-09-20). Il rendait l'année entière
      # d'un coup : 2 445 lignes et 2,7 Mo de HTML sur 2026, et ça grossit de
      # mois en mois. Le compteur « à affecter » reste global — c'est le
      # chiffre qui doit tomber à zéro, pas celui de la page qu'on regarde.
      @total = scope.count
      @entries = scope.paginate(page: params[:page], per_page: JOURNAL_PAR_PAGE)
      @comment_counts = comment_counts(@entries)

      @pending_count = CashEntry.pending.count
      @pending_cents = CashEntry.pending.sum(:amount_cents)
    end

    # L'écran de travail : ce qui reste à affecter, et rien d'autre.
    # Cet écran est une FILE D'ATTENTE : on y traite quelques lignes, pas dix
    # mille. Il faisait pourtant, pour CHAQUE ligne en attente, un rapprochement
    # de séjour qui coûte plus d'une seconde. Tant que le journal tenait en une
    # poignée de lignes, personne ne l'a vu ; à 10 133 lignes reprises, l'écran
    # demandait plus de trois heures et tombait en timeout.
    #
    # Tout le travail est donc borné à la PAGE affichée (`charger_pistes`). Le
    # compteur, lui, reste global : savoir combien de lignes attendent est
    # l'information la plus utile de cet écran, et elle ne coûte qu'un COUNT.
    def unallocated
      @pending_total = CashEntry.pending.count

      # La file se FILTRE (epic #288, phase 4) : recherche, compte ou famille
      # de comptes, période, sens, montant. L'arrêté du mois y renvoie filtré
      # sur Stripe quand une recette attend sa correspondance (epic #250).
      # Sans filtre, on retombe sur la file entière. Le calcul des pistes reste
      # borné à la page affichée : filtrer ne le fait jamais porter sur tout.
      @filter = Finance::QueueFilter.new(queue_filter_params)
      @accounts = CashAccount.ordered
      scope = @filter.scope
      @filtered_total = scope.count

      @entries = page_de_la_file(scope)
      charger_pistes(@entries)
    end

    # « Proposer pour toutes les lignes affichées » (Michael, 2026-11-26).
    # Jev, qui ne se demandait qu'à l'ouverture d'une ligne, est demandé ici
    # pour toute la page de la file — mêmes filtres, même page — en une fois.
    # Rien n'est affecté : on n'écrit que des propositions, qui se revoient
    # ensuite dans `propositions`.
    def propose
      @filter = Finance::QueueFilter.new(queue_filter_params)
      jev = Jev::Client.new
      Finance::SuggestAllocations.new(cash_entries: page_de_la_file(@filter.scope), whodunnit: current_user&.email,
                                      jev: jev).run!

      redirect_to finance_unallocated_propositions_path(revue_params),
                  alert: (jev.configured? ? nil : "Jev n'est pas configuré : seules les règles ont pu proposer.")
    end

    # La revue des propositions de la page : rangées par lot (une règle, ou
    # un compte proposé par Jev), chacune à valider ou à refuser, et chaque lot
    # à accepter d'un coup, case par case. Cet écran ne demande RIEN à Jev :
    # il lit ce que `propose` a posé.
    def propositions
      @filter = Finance::QueueFilter.new(queue_filter_params)
      @pending_total = CashEntry.pending.count
      @entries = page_de_la_file(@filter.scope)
      charger_pistes(@entries)
      @revue = Finance::ProposalReview.new(@entries, pistes: pistes_par_ligne(@entries))
      @revue_params = revue_params
    end

    # Le cadre de la proposition d'une ligne de la file « À affecter ». Jev
    # répond en environ 300 ms : demandé ligne par ligne, à la volée, il ne
    # retient jamais l'écran, et une page de 50 lignes se complète en quelques
    # secondes. La ligne n'est demandée qu'une fois (`jev_checked_at`).
    def suggestion
      Finance::SuggestAllocations.new(cash_entries: [@entry], whodunnit: current_user&.email,
                                      jev: Jev::Client.new).run!
      charger_artisans
      render partial: "suggestion", locals: { entry: @entry, suggestion: @entry.allocation_suggestions.pending.ordered.first }
    end

    # Le choix d'un séjour à la main, chargé à l'ouverture d'une ligne de la
    # file « À affecter » (Michael, 2026-10-19) : la liste des séjours pèse,
    # elle ne se calcule que pour la ligne qu'on ouvre.
    def stays
      charger_sejours
      render partial: "stay_frame", locals: { entry: @entry, stay_choices: @stay_choices,
                                              proposed_stay_id: @proposed_stay_id }
    end

    def show
      breadcrumb @entry.label, finance_cash_entry_path(@entry), match: :exact

      @allocations = @entry.cash_allocations.includes(:general_account, :team, :legal_entity, :document).ordered
      @allocation = CashAllocation.new(amount_cents: @entry.remaining_cents)
      @general_accounts = GeneralAccount.actives.ordered
      @teams = Team.ordered
      @entities = LegalEntity.actives.ordered
      @events = recent_events
      charger_artisans
      charger_sejours
      charger_factures_vente
    end

    # Le détail d'une ligne, ouvert en modale depuis la file « À affecter »
    # (epic #288, phase 5). Quand les quatre colonnes ne suffisent pas, c'est
    # ici qu'on lit la date de valeur, le code opération, l'IBAN et la
    # référence du relevé — sans quitter sa page de la file. La modale montre,
    # elle ne classe pas : on affecte dans la file. La page pleine (`show`)
    # reste l'URL qu'on partage.
    def detail
      @allocations = @entry.cash_allocations.includes(:general_account, :team, :legal_entity).ordered
      # Même raison que `Finance::AccountsController#poste` : le layout de
      # l'application porte déjà un cadre « modal » vide, que Turbo prendrait.
      render layout: "modal"
    end

    def new
      @entry = CashEntry.new(entry_date: Date.current)
      @accounts = CashAccount.actives.ordered
    end

    def create
      @entry = CashEntry.new(entry_params)

      if @entry.save
        redirect_to finance_cash_entry_path(@entry), notice: "Ligne de trésorerie créée."
      else
        @accounts = CashAccount.actives.ordered
        flash.now[:alert] = @entry.errors.full_messages.to_sentence
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @accounts = CashAccount.actives.ordered
    end

    def update
      if @entry.update(entry_params)
        redirect_to finance_cash_entry_path(@entry), notice: "Ligne mise à jour."
      else
        @accounts = CashAccount.actives.ordered
        flash.now[:alert] = @entry.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_entity
      end
    end

    # Le virement qui solde le compte d'un membre (epic #246, phase 2). Un geste,
    # pas deux : l'écriture sur son compte et l'affectation de la ligne bancaire
    # tombent ensemble ou pas du tout.
    def payout
      compte = MemberAccount.find(params[:member_account_id])
      # Sans montant explicite, on solde : c'est le geste courant. Le paramètre
      # existe pour un virement partiel, et c'est lui qui se fait refuser s'il
      # dépasse ce que le compte attend.
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      Finance::RecordMemberPayout.new(
        member_account: compte, cash_entry: @entry, amount_cents: montant,
        whodunnit: current_user&.email
      ).run!

      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        notice: "Virement à #{compte.name} enregistré — son compte est soldé.")
    rescue Finance::RecordMemberPayout::NotCreditor, Finance::RecordMemberPayout::TooMuch,
           Finance::RecordMemberPayout::MissingAccount, Finance::RecordMemberPayout::WrongDirection,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Le règlement d'un habitant encaissé depuis une ligne ENTRANTE (issue
    # #349) : le miroir de `payout`. Un geste, pas deux — le règlement sur son
    # compte courant et l'affectation de la ligne bancaire tombent ensemble ou
    # pas du tout.
    def settle
      compte = MemberAccount.find(params[:member_account_id])
      # Sans montant explicite, tout ce qui reste sur la ligne va au poste choisi.
      # Le champ montant de la proposition sert à couper un virement qui paie
      # deux choses.
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      reglement = Finance::RecordMemberSettlement.new(
        member_account: compte, cash_entry: @entry, amount_cents: montant,
        flow: params[:flow], whodunnit: current_user&.email
      )
      reglement.run!

      notice = if reglement.linked_existing?
                 "Ligne reliée au règlement de #{compte.name} déjà sur son compte — aucun second règlement."
               else
                 "Règlement de #{compte.name} enregistré sur le poste " \
                   "#{AccountEntry::FLOW_LABELS.fetch(params[:flow], 'Divers')}."
               end
      apres_affectation(@entry, finance_unallocated_cash_entries_path, notice: notice)
    # La contrainte d'unicité sur `account_entries.idempotency_key` a tranché :
    # ce virement est déjà imputé sur ce compte, et la transaction n'a rien
    # écrit. Ce n'est pas une erreur — sur un écran qui aligne des dizaines de
    # propositions, le double clic et le retour-arrière sont la règle, pas
    # l'exception. Le message brut de Postgres ne se montre pas à quelqu'un qui
    # encode, d'où ce `rescue` distinct des refus métier.
    rescue ActiveRecord::RecordNotUnique
      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        alert: "Ce virement est déjà imputé sur #{compte.name} — rien n'a été enregistré une seconde fois.")
    rescue Finance::RecordMemberSettlement::TooMuch,
           Finance::RecordMemberSettlement::MissingAccount, Finance::RecordMemberSettlement::WrongDirection,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Payer une facture d'achat depuis une ligne sortante (epic #240, phase 4).
    # La proposition n'a rien écrit : c'est CE clic qui crée l'allocation.
    def pay_invoice
      facture = PurchaseInvoice.find(params[:purchase_invoice_id])
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      Finance::RecordInvoicePayment.new(
        purchase_invoice: facture, cash_entry: @entry, amount_cents: montant,
        whodunnit: current_user&.email
      ).run!

      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        notice: "#{facture.payable_label} rapprochée de cette ligne.")
    rescue Finance::RecordInvoicePayment::NotPayable, Finance::RecordInvoicePayment::TooMuch,
           Finance::RecordInvoicePayment::WrongDirection, Finance::RecordInvoicePayment::MissingAccount,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Rapprocher une ligne sortante d'une note de frais ou de mission (epic #241,
    # phase 3). La proposition n'a rien écrit : c'est CE clic qui affecte.
    def pay_expense_report
      note = ExpenseReport.find(params[:expense_report_id])
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      Finance::RecordExpenseReportPayment.new(
        expense_report: note, cash_entry: @entry, amount_cents: montant,
        whodunnit: current_user&.email
      ).run!

      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        notice: "#{note.payable_label} rapprochée de cette ligne.")
    rescue Finance::RecordExpenseReportPayment::NotPayable,
           Finance::RecordExpenseReportPayment::TooMuch,
           Finance::RecordExpenseReportPayment::WrongDirection,
           Finance::RecordExpenseReportPayment::MissingAccount,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Rapprocher une ligne sortante d'un relevé de porteur d'activité (epic
    # #244, phase 3). Depuis la proposition de la file, ou depuis la fiche de la
    # ligne avec le numéro du relevé tapé à la main.
    def pay_carrier_statement
      releve = CarrierStatement.find_by(id: params[:carrier_statement_id].to_s.delete("#")[/\d+/])
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      Finance::RecordCarrierStatementPayment.new(
        carrier_statement: releve, cash_entry: @entry, amount_cents: montant,
        whodunnit: current_user&.email
      ).run!

      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        notice: "#{releve.payable_label} rapproché de cette ligne.")
    rescue Finance::RecordCarrierStatementPayment::NotPayable,
           Finance::RecordCarrierStatementPayment::TooMuch,
           Finance::RecordCarrierStatementPayment::WrongDirection,
           Finance::RecordCarrierStatementPayment::MissingAccount,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Rapprocher une ligne sortante d'un relevé de dépôt-vente en mode virement
    # (epic #248, phase 3), depuis la proposition de la file.
    def pay_consignment_report
      releve = ConsignmentReport.find_by(id: params[:consignment_report_id].to_s[/(\d+)\z/, 1])
      montant = params[:amount].presence && (params[:amount].to_s.tr(",", ".").to_f * 100).round

      Finance::RecordConsignmentReportPayment.new(
        consignment_report: releve, cash_entry: @entry, amount_cents: montant,
        whodunnit: current_user&.email
      ).run!

      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        notice: "#{releve.payable_label} rapproché de cette ligne.")
    rescue Finance::RecordConsignmentReportPayment::NotPayable,
           Finance::RecordConsignmentReportPayment::TooMuch,
           Finance::RecordConsignmentReportPayment::WrongDirection,
           Finance::RecordConsignmentReportPayment::MissingAccount,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Rapprocher une ligne bancaire de son versement Stripe (epic #250, phase 2).
    # La proposition n'a rien écrit : c'est CE clic qui affecte.
    def reconcile_payout
      versement = StripePayout.find(params[:stripe_payout_id])

      Finance::RecordStripePayoutReconciliation.new(
        stripe_payout: versement, cash_entry: @entry, whodunnit: current_user&.email
      ).run!

      apres_affectation(@entry, finance_unallocated_cash_entries_path,
                        notice: "Versement Stripe #{versement.account_label} rapproché de cette ligne.")
    rescue Finance::RecordStripePayoutReconciliation::WrongDirection,
           Finance::RecordStripePayoutReconciliation::AlreadyReconciled,
           Finance::RecordStripePayoutReconciliation::AmountMismatch,
           Finance::RecordStripePayoutReconciliation::PerPayoutUnsupported,
           Finance::VentilateStripePayout::Unbalanced,
           Finance::VentilateStripePayout::MissingMapping,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordNotFound, ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Encaisser une facture de vente depuis une ligne (epic #240, phase 6 ;
    # toute facture du registre depuis le 2026-10-30). Facture de séjour : la
    # ligne ventile le séjour, aucune écriture de vente (décision 8). Facture
    # passée au journal Ventes : la ligne s'impute sur le 400000 du tiers. Le
    # montant est facultatif : sans lui, ce qui reste dû, dans la limite de la
    # ligne.
    def collect_sales_invoice
      facture = SalesInvoice.find_by(id: params[:sales_invoice_id])
      if facture.nil?
        return apres_affectation(@entry, finance_cash_entry_path(@entry), alert: "Choisis une facture de vente.")
      end

      montant = params[:amount].present? ? (params[:amount].to_s.tr(",", ".").to_f * 100).round : nil
      Finance::RecordSalesInvoicePayment.new(
        sales_invoice: facture, cash_entry: @entry, amount_cents: montant, whodunnit: current_user&.email
      ).run!

      suite = if facture.on_issue?
                facture.reload.paid? ? "elle est soldée." : "il reste #{Money.new(facture.remaining_cents, 'EUR').format} à encaisser."
              else
                "la recette est ventilée selon le séjour, l'IBAN est mémorisé pour ce client."
              end
      apres_affectation(@entry, finance_unallocated_cash_entries_path, notice: "#{facture.label} rapprochée — #{suite}")
    rescue Finance::RecordSalesInvoicePayment::WrongDirection,
           Finance::RecordSalesInvoicePayment::AlreadyPaid,
           Finance::RecordSalesInvoicePayment::NoVentilableSource,
           Finance::RecordSalesInvoicePayment::TooMuch,
           Finance::RecordSalesInvoicePayment::MissingAccount,
           Finance::VentilateStay::EmptyQuote, Finance::VentilateStay::MissingMapping,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    # Ventiler un séjour : les lignes viennent du devis reconstruit, la base est
    # l'argent reçu, et c'est un humain qui déclenche. L'IBAN du tiers est
    # mémorisé pour ce client — c'est ce qui fera que le prochain virement se
    # rapprochera tout seul. Le montant est facultatif (Michael, 2026-10-30) :
    # sans lui, tout ce que la ligne porte encore ; avec lui, le reste attend
    # une affectation à la main (le bar payé avec la nuitée).
    def ventilate
      # Depuis la fiche, le séjour se choisit dans une liste (Michael,
      # 2026-10-19) : un envoi sans choix se refuse en mots, pas en 404.
      stay = Stay.find_by(id: params[:stay_id])
      return apres_affectation(@entry, finance_cash_entry_path(@entry), alert: "Choisis d'abord un séjour.") unless stay

      montant = Monetize.parse(params[:amount].to_s).cents if params[:amount].present?
      lignes = Finance::RecordStayVentilation.new(stay: stay, cash_entry: @entry, amount_cents: montant,
                                                  whodunnit: current_user&.email).run!

      paiement = Stays::SyncBankPayments.summary(stay: stay.reload, cash_entry: @entry)
      reste = @entry.reload.remaining_cents
      apres_affectation(@entry, finance_cash_entry_path(@entry),
                        notice: ["Séjour ##{stay.id} ventilé en #{lignes.size} ligne(s) — l'IBAN est mémorisé pour ce client.",
                                 ("Reste #{Money.new(reste.abs, 'EUR').format} à affecter." unless reste.zero?),
                                 paiement].compact.join(" "))
    rescue Finance::RecordStayVentilation::InvalidAmount,
           Finance::VentilateStay::EmptyQuote, Finance::VentilateStay::MissingMapping,
           Accounting::PostDocument::MissingFiscalYear => e
      apres_affectation(@entry, finance_cash_entry_path(@entry), alert: e.message)
    end

    def post_entry
      Accounting::PostCashEntry.new(cash_entry: @entry, whodunnit: current_user&.email).run!
      redirect_to finance_cash_entry_path(@entry), notice: "Ligne comptabilisée — l'écriture est au grand livre."
    rescue Accounting::PostCashEntry::NotFullyAllocated, Accounting::PostCashEntry::AlreadyPosted,
           Accounting::PostDocument::MissingFiscalYear => e
      redirect_to finance_cash_entry_path(@entry), alert: e.message
    end

    def unpost
      Accounting::UnpostCashEntry.new(cash_entry: @entry, whodunnit: current_user&.email).run!
      redirect_to finance_cash_entry_path(@entry),
                  notice: "Passation annulée — l'écriture a été contre-passée, la ligne est réaffectable."
    rescue Accounting::UnpostCashEntry::NotPosted, Accounting::UnpostCashEntry::ClosedFiscalYear => e
      redirect_to finance_cash_entry_path(@entry), alert: e.message
    end

    def exclude
      motif = params[:reason].presence
      if motif.blank?
        return redirect_to finance_cash_entry_path(@entry),
                           alert: "Une exclusion demande un motif — c'est ce qui la rend relisible plus tard."
      end

      @entry.exclude!(motif)
      redirect_to finance_cash_entry_path(@entry), notice: "Ligne exclue : #{motif}"
    end

    private

    def get_entry = @entry = CashEntry.find(params[:id])

    # Le choix d'un séjour à la main (Michael, 2026-10-19), sur une ligne
    # entrante qui porte encore quelque chose : « Ventiler ce séjour » répartit
    # le montant choisi, ce qui reste par défaut (Michael, 2026-10-30 : le bar
    # peut être affecté avant ou après la nuitée).
    # Les factures de vente qui attendent encore quelque chose, pour les
    # rapprocher à la main depuis la fiche : une ligne entrante encaisse une
    # facture, une ligne sortante rembourse une note de crédit.
    def charger_factures_vente
      return if @entry.posted? || @entry.status == "excluded" || @entry.remaining_cents.zero?

      scope = SalesInvoice.issued.includes(:third_party, :customer, :legal_entity).ordered
      scope = @entry.amount_cents.positive? ? scope.invoices : scope.credit_notes.where(credited_invoice_id: nil, posting_mode: "on_issue")
      @sales_invoice_choices = scope.limit(300).to_a
      @proposed_sales_invoice_id = Finance::MatchSalesInvoices.new(invoices: @sales_invoice_choices).for_entry(@entry).first&.invoice&.id
    end

    def charger_sejours
      return unless @entry.incoming? && @entry.status == "pending" && @entry.remaining_cents.positive?

      choix = Finance::StayChoices.new(cash_entry: @entry)
      @stay_choices = choix.choices
      @proposed_stay_id = choix.proposed_stay_id
    end

    def entry_params
      permitted = params.require(:cash_entry).permit(:cash_account_id, :entry_date, :value_date, :label,
                                                     :counterparty_name, :counterparty_iban, :communication,
                                                     :external_ref, :statement_ref, :amount)
      amount = permitted.delete(:amount)
      permitted[:amount_cents] = Monetize.parse(amount.to_s).cents if amount.present?
      permitted
    end

    # La page de la file telle qu'elle s'affiche : la revue des propositions
    # porte sur EXACTEMENT les lignes que l'on avait sous les yeux.
    def page_de_la_file(scope)
      scope.includes(:cash_account, allocation_suggestions: [:general_account, :allocation_rule, :team],
                     cash_allocations: [:general_account, :team, :legal_entity])
           .paginate(page: params[:page], per_page: PAR_PAGE)
    end

    def revue_params = @filter.to_params.merge(page: params[:page].presence).compact

    def queue_filter_params
      params.slice(*Finance::QueueFilter::KEYS).permit(*Finance::QueueFilter::KEYS)
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end
  end
end
