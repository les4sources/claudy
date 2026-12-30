module Finance
  # Le grand livre général : toutes les lignes d'un compte, dans l'ordre, avec le
  # solde qui court. C'est la lecture qui permet de répondre « d'où vient ce
  # chiffre » sans rouvrir un tableur.
  # Écran React (`app/frontend/pages/finance/ledger/index.tsx`).
  class LedgerController < ::InertiaController
    include AccountingReactScreen
    open_to_entity_readers :index, :export
    include Finance::BooksPeriod

    def index
      load_books_period
      load_account_filters

      render inertia: {
        **books_props([(["Exporter ce compte", finance_export_ledger_path(books_params)] if @account),
                       ["Exporter tout le grand livre", finance_export_ledger_path(books_params(general_account_id: nil, third_party_id: nil))]].compact),
        filter: { account_id: @account&.id.to_s, third_party_id: @without_third_party ? "none" : @third_party&.id.to_s },
        targets: entity_reader? ? [] : select_options(Accounting::ChangeLineAccount.target_accounts),
        accounts: GeneralAccount.ordered.map { |account| { value: account.id.to_s, label: account.to_s } },
        third_parties: [{ value: "none", label: "(sans tiers)" }] + ThirdParty.ordered.map { |party| { value: party.id.to_s, label: party.name } },
        account: (section_props if @account),
        # Au clic seulement : l'écriture lue en fenêtre (`?ecriture=`), et ce qui
        # empêche de changer le compte d'une ligne (`?ligne=`).
        entry: InertiaRails.optional { entry_props },
        refusal: InertiaRails.optional { refusal_props }
      }
    end

    # Tout le grand livre de la structure ; avec un compte, ce que l'écran montre.
    def export
      load_books_period
      load_account_filters
      return redirect_unexportable(finance_ledger_path(books_params)) unless books_exportable?

      workbook = Accounting::BooksWorkbook.new(entity: @entity, from: @from, to: @to)
      content = @account ? workbook.ledger(account: @account, third_party_id: third_party_filter) : workbook.ledger
      send_workbook content, workbook.filename("grand-livre", account: @account)
    end

    private

    # Le solde d'ouverture est celui d'AVANT la période lue, sinon la première
    # ligne affichée semblerait sortir de nulle part. Il suit la convention
    # de `Accounting::Balances` : l'à-nouveau de l'exercice quand il existe,
    # et des charges et produits qui repartent de zéro chaque année.
    def section_props
      section = Accounting::GeneralLedger.new(
        entities: @entity || @entities.to_a, from: @from, to: @to, account: @account, third_party_id: third_party_filter
      ).section(@account)

      # Un compte de banque ou de caisse suit ses relevés : rien à y changer.
      changeable = !entity_reader? && Accounting::PostManualEntry.treasury_account_ids.exclude?(@account.id)

      { id: @account.id, code: @account.code, label: @account.to_s, opening_cents: section.opening_cents, closing_cents: section.closing_cents, detail: account_detail,
        lines: section.running.map { |line, running| line_props(line, running, changeable) } }
    end

    # Le report et le solde s'ouvrent : l'écran y ajoute la colonne.
    def account_detail
      amount_detail("ecritures", comptes: @account.id, tiers: @without_third_party ? "aucun" : @third_party&.id, structures: @entity&.id,
                                 du: @from.iso8601, au: @to.iso8601)
    end

    def line_props(line, running, changeable)
      entry = line.journal_entry
      { id: line.id, entry_id: entry.id, date: entry.entry_date.iso8601, date_label: long_date(entry.entry_date), reference: entry.reference, url: entry_url(entry),
        label: line.label.presence || entry.label, third_party: line.third_party&.name, team: line.team&.name,
        debit_cents: line.debit_cents, credit_cents: line.credit_cents, balance_cents: running,
        change_url: (finance_journal_line_path(line) if changeable && !entry.locked?) }
    end

    def entry_props
      entry = JournalEntry.includes(*Bookkeeping::JournalEntryProps::INCLUDES).find_by(id: params[:ecriture])
      return if entry.nil?

      Bookkeeping::JournalEntryProps.new(view: helpers).sheet(entry).merge(url: entry_url(entry))
    end

    def refusal_props
      line = JournalLine.find_by(id: params[:ligne])
      return if line.nil? || entity_reader?

      reason = Accounting::ChangeLineAccount.new(line: line).refusal
      { reason: reason, origin: (Accounting::EntryOrigin.new(line.journal_entry).path if reason) }
    end

    # La fiche de l'écriture ; pour une opération diverse, la sienne (motif,
    # pièce, extourne).
    def entry_url(entry)
      entry.source_type == "ManualEntry" && !entity_reader? ? finance_manual_entry_path(entry.source_id) : finance_journal_entry_path(entry)
    end

    def load_account_filters
      @account = GeneralAccount.find_by(id: params[:general_account_id])
      # Le filtre par tiers (2026-10-30), ouvert depuis la balance tiers.
      # « none » = les lignes posées sans tiers.
      @without_third_party = params[:third_party_id] == "none"
      @third_party = ThirdParty.find_by(id: params[:third_party_id]) unless @without_third_party
    end

    def third_party_filter
      return nil if @without_third_party

      @third_party&.id || Accounting::GeneralLedger::ANY
    end
  end
end
