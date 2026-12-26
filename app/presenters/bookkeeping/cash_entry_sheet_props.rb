module Bookkeeping
  # La fiche d'une ligne de trésorerie : la page qu'on partage. Ses montants,
  # ses affectations, et tout ce qu'on peut encore en faire.
  class CashEntrySheetProps < BaseProps
    MAX_SALES_INVOICES = 300

    def initialize(entry, view:)
      super(view: view)
      @entry = entry
    end

    def to_h
      posted = entry.posted?
      open = !posted && entry.status != "excluded"
      {
        entry: {
          id: entry.id, label: entry.label, account: entry.cash_account.name, date: long_date(entry.entry_date),
          value_date: (long_date(entry.value_date) if entry.value_date != entry.entry_date),
          counterparty: entry.counterparty_name.presence, iban: entry.counterparty_iban.presence, communication: entry.communication.presence,
          amount_cents: entry.amount_cents, allocated_cents: entry.allocated_cents, remaining_cents: entry.remaining_cents,
          status: { kind: CashEntryProps::STATUS_KINDS.fetch(entry.status), label: entry.status_label },
          excluded_reason: entry.excluded_reason.presence, open: open, complete: entry.fully_allocated?,
          reallocatable: entry.cash_allocations.any? && entry.status != "excluded"
        },
        consignor: consignor, journal_entry: (journal_entry if posted), allocations: allocations,
        stays: self.class.stays(entry, view: view), sales_invoices: (sales_invoices if open && !entry.remaining_cents.zero?),
        form: (form if open),
        urls: { index: view.finance_cash_entries_path, reallocate: view.edit_finance_cash_entry_reallocation_path(entry),
                unpost: view.unpost_finance_cash_entry_path(entry), post: view.post_entry_finance_cash_entry_path(entry),
                exclude: view.exclude_finance_cash_entry_path(entry) }
      }
    end

    # Le choix d'un séjour à la main (Michael, 2026-10-19), sur une ligne
    # entrante qui porte encore quelque chose. Chaque choix porte ce que son
    # séjour attend encore, plafonné à ce que la ligne porte (2026-10-30).
    def self.stays(entry, view:)
      return unless entry.incoming? && entry.status == "pending" && entry.remaining_cents.positive?

      finder = Finance::StayChoices.new(cash_entry: entry)
      { options: finder.choices.map { |choice| { value: choice.stay.id.to_s, label: choice.label, amount_cents: choice.amount_cents } },
        proposed_id: finder.proposed_stay_id.to_s, remaining_cents: entry.remaining_cents, url: view.ventilate_finance_cash_entry_path(entry) }
    end

    private

    attr_reader :entry

    # Un virement du carnet Artisanat sait à qui il revient (epic #359) : il
    # compte dans le « reçu en banque » de son relevé du mois.
    def consignor
      return unless entry.consignor

      report = entry.consignor.consignment_reports.for_month(entry.entry_date).first
      { name: entry.consignor.name, report: report && { label: report.period_label, url: view.finance_consignment_report_path(report) } }
    end

    def journal_entry
      { reference: entry.journal_entry.reference, url: view.finance_journal_entry_path(entry.journal_entry),
        ledger_url: view.finance_ledger_path(general_account_id: entry.cash_account.general_account_id,
                                             from: entry.entry_date.beginning_of_year, to: entry.entry_date.end_of_year) }
    end

    def allocations
      rows = CashEntryProps.new(view: view)
      entry.cash_allocations.includes(:general_account, :team, :legal_entity).ordered.map do |allocation|
        rows.allocation(allocation).merge(remove_url: view.finance_cash_entry_allocation_path(entry, allocation))
      end
    end

    # Les factures de vente qui attendent encore quelque chose (Michael,
    # 2026-10-30) : une ligne entrante encaisse une facture, une ligne sortante
    # rembourse une note de crédit.
    def sales_invoices
      scope = SalesInvoice.issued.includes(:third_party, :customer, :legal_entity).ordered
      scope = entry.incoming? ? scope.invoices : scope.credit_notes.where(credited_invoice_id: nil, posting_mode: "on_issue")
      invoices = scope.limit(MAX_SALES_INVOICES).to_a
      return if invoices.empty?

      proposed = Finance::MatchSalesInvoices.new(invoices: invoices).for_entry(entry).first&.invoice
      { options: invoices.map { |invoice| { value: invoice.id.to_s, label: sales_invoice_label(invoice) } }, proposed_id: proposed&.id.to_s,
        url: view.collect_sales_invoice_finance_cash_entry_path(entry) }
    end

    def sales_invoice_label(invoice)
      "#{invoice.number} · #{invoice.customer_name || '—'} · reste #{view.number_to_currency(invoice.remaining_cents / 100.0)} · #{invoice.legal_entity.name}"
    end

    def form
      choices = AllocationChoices.new(view: view)
      { choices: choices.to_h, line: choices.line(entry) }
    end
  end
end
