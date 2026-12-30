module Bookkeeping
  # Les montants reportés d'un exercice (`Accounting::CarriedItems`), pour
  # l'écran React : par compte, chaque montant, ce qui l'a soldé, et les
  # mouvements du même montant qui le solderaient.
  class CarriedItemsProps < BaseProps
    # Les comptes d'actif se reportent au débit, ceux de passif au crédit : un
    # montant se lit en positif dans son sens habituel.
    CREDIT_PREFIXES = %w[492 493].freeze

    def initialize(fiscal_year, view:)
      super(view: view)
      @year = fiscal_year
      @carried = Accounting::CarriedItems.new(fiscal_year: fiscal_year)
    end

    def accounts = @carried.accounts.map { |account| account_props(account) }

    private

    def account_props(account)
      general_account = account.general_account
      sign = general_account.code.start_with?(*CREDIT_PREFIXES) ? -1 : 1
      {
        id: general_account.id, code: general_account.code, name: general_account.name, settled_by: account.settled_by,
        inactive: !general_account.active? || general_account.deleted?,
        carried_cents: sign * account.carried_cents, open_cents: sign * account.open_cents,
        ledger_url: view.finance_ledger_path(general_account_id: general_account.id, legal_entity_id: @year.legal_entity_id, from: @year.starts_on, to: @year.ends_on),
        open_items: account.open_items.map { |item| item_props(item, sign).merge(open_props(account, item)) },
        settled_items: account.settled_items.map { |item| item_props(item, sign) }
      }
    end

    def item_props(item, sign)
      entry = item.line.journal_entry
      {
        id: item.line.id, label: item_label(item.line), date_label: long_date(entry.entry_date), reference: entry.reference, entry_id: entry.id,
        third_party: item.line.third_party&.name, cents: sign * item.cents, open_cents: sign * item.open_cents,
        settlements: item.settlements.map do |line, cents|
          { label: line.label.presence || line.journal_entry.label, sub: line.journal_entry.reference, date_label: long_date(line.journal_entry.entry_date),
            cents: sign * cents, entry_id: line.journal_entry_id }
        end
      }
    end

    # L'à-nouveau ne dit pas de quoi il est fait : on dit d'où il vient.
    def item_label(line)
      entry = line.journal_entry
      return "Report de #{entry.fiscal_year.starts_on.year - 1}, sans détail" if entry.journal == "opening"

      line.label.presence || entry.label
    end

    def open_props(account, item)
      return { candidates: [], candidate_count: 0, manual_url: nil } if @year.closed?

      found = @carried.candidates(account, item)
      ids = { fiscal_year_id: @year.id, account_id: account.general_account.id, line_id: item.line.id }
      {
        candidates: found.cash_entries.map { |entry| cash_props(entry, ids) } + found.journal_lines.map { |line| line_props(line, ids) },
        candidate_count: found.count,
        manual_url: view.new_finance_manual_entry_path(prefill: "reporte", legal_entity_id: @year.legal_entity_id, date: @year.starts_on,
                                                       compte: account.general_account.id, ligne: item.line.id)
      }
    end

    def cash_props(entry, ids)
      {
        key: "cash-#{entry.id}", label: entry.counterparty_name.presence || entry.label, sub: entry.communication.presence,
        date_label: long_date(entry.entry_date), place: "À affecter", place_name: entry.cash_account.name, pending: true,
        effect: nil, cents: entry.amount_cents.abs, url: view.finance_cash_entry_path(entry), refusal: nil, settle_url: view.finance_settle_carried_items_path(**ids, cash_entry_id: entry.id)
      }
    end

    def line_props(line, ids)
      entry = line.journal_entry
      source = entry.source
      {
        key: "line-#{line.id}", label: (source.counterparty_name.presence if source.is_a?(CashEntry)) || line.third_party&.name || line.label.presence || entry.label,
        sub: (source.communication.presence if source.is_a?(CashEntry)) || line.label.presence || entry.label,
        date_label: long_date(entry.entry_date), place: line.general_account.code, place_name: line.general_account.name, pending: false,
        effect: effect(line), cents: line.amount_cents, url: Accounting::EntryOrigin.new(entry).path,
        refusal: Accounting::ChangeLineAccount.new(line: line).refusal, settle_url: view.finance_settle_carried_items_path(**ids, journal_line_id: line.id)
      }
    end

    # Ce que le geste change au résultat de l'exercice.
    def effect(line)
      return unless [6, 7].include?(line.general_account.klass)

      line.credit_cents.positive? ? "down" : "up"
    end
  end
end
