module Bookkeeping
  # Encoder une ligne de trésorerie à la main, ou en corriger une.
  class CashEntryFormProps < BaseProps
    def initialize(entry, view:)
      super(view: view)
      @entry = entry
    end

    def to_h
      {
        entry: { cash_account_id: field(@entry.cash_account_id), entry_date: field(@entry.entry_date),
                 amount_cents: (@entry.amount_cents if @entry.persisted?), label: field(@entry.label),
                 counterparty_name: field(@entry.counterparty_name), counterparty_iban: field(@entry.counterparty_iban),
                 communication: field(@entry.communication) },
        # Un compte retiré depuis reste choisi sur sa ligne.
        accounts: records(CashAccount.actives.or(CashAccount.where(id: @entry.cash_account_id)).ordered),
        urls: { save: @entry.persisted? ? view.finance_cash_entry_path(@entry) : view.finance_cash_entries_path,
                back: @entry.persisted? ? view.finance_cash_entry_path(@entry) : view.finance_cash_entries_path }
      }
    end
  end
end
