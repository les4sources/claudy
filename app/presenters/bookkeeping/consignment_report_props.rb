module Bookkeeping
  # Le dépôt-vente : les relevés d'un mois, la fiche de l'un d'eux, et l'année
  # par artisan.
  class ConsignmentReportProps < BaseProps
    STATUSES = { "requested" => "wait", "declared" => "todo", "verified" => "pre", "settled" => "ok" }.freeze

    def index(reports, month:, missing:)
      {
        month: { label: month_name(month), value: month.strftime("%Y-%m"), previous_url: month_url(month - 1.month), next_url: month_url(month + 1.month) },
        reports: reports.map { |report| row(report) },
        totals: { declared: reports.count { |report| !report.requested? }, **sums(reports) },
        missing: missing.map(&:name),
        urls: { yearly: view.yearly_finance_consignment_reports_path(year: month.year), consignors: view.consignors_path }
      }
    end

    def sheet(report, invoices:)
      consignor = report.consignor
      path = view.finance_consignment_report_path(report)
      {
        report: {
          reference: report.reference, consignor: consignor.name, period: report.period_label, status: status(report), editable: report.editable_by_admin?,
          sheet_numbers: report.sheet_numbers.presence, frozen_on: long_date(report.verified_at&.to_date), settled_on: long_date(report.settled_on),
          commission_percent: report.applied_commission_percent, **amounts(report), settlement: consignor.settlement_mode_label,
          iban: (consignor.iban_masked if consignor.paid_by_transfer? && consignor.iban.present?),
          entry_url: report.journal_entry && view.finance_journal_entry_path(report.journal_entry)
        },
        lines: report.consignment_report_lines.ordered.map do |line|
          { id: line.id, label: line.label, quantity: line.quantity, unit_price_cents: line.unit_price_cents.to_i, amount_cents: line.amount_cents.to_i }
        end,
        bank: bank(report), invoicing: (invoicing(report, invoices) if consignor.invoice?), step: step(report),
        urls: { index: view.finance_consignment_reports_path(month: report.period_month.strftime("%Y-%m")), self: path,
                verify: view.verify_finance_consignment_report_path(report), settle: view.settle_finance_consignment_report_path(report),
                repost: view.repost_finance_consignment_report_path(report), payables: view.finance_payables_path }
      }
    end

    # Les totaux d'un mois pas encore vérifié y entrent vivants : les taire
    # donnerait un chiffre faux.
    def yearly(rows, year:)
      totals = %i[reports settled gross_cents commission_cents net_cents].index_with { |name| rows.sum { |row| row[name] } }
      {
        year: year, totals: totals,
        rows: rows.map { |row| row.except(:consignor, :list).merge(id: row[:consignor].id, name: row[:consignor].name, months: row[:list].map { |report| month_share(report) }) },
        urls: { previous: view.yearly_finance_consignment_reports_path(year: year - 1), next: view.yearly_finance_consignment_reports_path(year: year + 1),
                month: view.finance_consignment_reports_path, csv: view.yearly_finance_consignment_reports_path(year: year, format: :csv) }
      }
    end

    private

    def status(report) = { kind: STATUSES.fetch(report.status), label: report.status_label }

    def month_url(month) = view.finance_consignment_reports_path(month: month.strftime("%Y-%m"))

    def amounts(report)
      { gross_cents: report.displayed_gross_cents, commission_cents: report.displayed_commission_cents, net_cents: report.displayed_net_cents }
    end

    def sums(reports)
      reports.map { |report| amounts(report) }.reduce({ gross_cents: 0, commission_cents: 0, net_cents: 0 }) { |total, part| total.merge(part) { |_, a, b| a + b } }
    end

    def row(report)
      { id: report.id, url: view.finance_consignment_report_path(report), consignor: report.consignor.name, reference: report.reference,
        status: status(report), when: moment(report), settlement: report.consignor.settlement_mode_label, **amounts(report),
        resend_url: (view.resend_finance_consignment_report_path(report) if report.editable_by_consignor?) }
    end

    def month_share(report)
      { label: "#{month_name(report.period_month).upcase_first} · #{report.reference}", url: view.finance_consignment_report_path(report), **amounts(report) }
    end

    def moment(report)
      return "déclaré le #{long_date(report.declared_at.to_date)}" if report.declared_at

      report.requested_at ? "sollicité le #{long_date(report.requested_at.to_date)}" : "pas encore sollicité"
    end

    # La banque sert de contrôle : ce qui est déclaré doit se retrouver en
    # virements rattachés à l'artisan, plus les espèces notées.
    def bank(report)
      {
        declared_cents: report.displayed_gross_cents, received_cents: report.received_cents, cash_cents: report.cash_declared_cents, gap_cents: report.bank_gap_cents,
        transfers: report.bank_transfers.ordered.map do |entry|
          { id: entry.id, date: long_date(entry.entry_date), communication: entry.communication.presence, cents: entry.amount_cents, url: view.finance_cash_entry_path(entry) }
        end
      }
    end

    # Mode « l'artisan facture » : le paiement de sa facture solde le relevé.
    # L'écart se dit, il ne se corrige jamais d'office.
    def invoicing(report, invoices)
      invoice = report.purchase_invoice
      {
        linked: invoice && {
          label: invoice.payable_label, status: invoice.status_label, total_cents: invoice.total_cents.to_i, url: view.finance_purchase_invoice_path(invoice),
          gap_cents: invoice.total_cents.to_i - report.displayed_net_cents, unlink_url: view.unlink_invoice_finance_consignment_report_path(report)
        },
        choices: (invoice ? [] : invoices).map do |candidate|
          { value: candidate.id.to_s, label: "#{candidate.payable_label} · #{view.humanized_money_with_symbol(Money.new(candidate.total_cents.to_i, 'EUR'))}" }
        end,
        urls: { link: view.link_invoice_finance_consignment_report_path(report), new_invoice: view.new_finance_purchase_invoice_path }
      }
    end

    # Ce qu'il reste à faire : un seul geste à la fois.
    def step(report)
      return { kind: "verify" } if report.editable_by_admin?
      return { kind: "done" } unless report.verified?
      return { kind: "await_invoice" } unless report.consignor.paid_by_transfer?
      return { kind: "settle" } unless report.posted?

      repost = Consignments::Repost.new(consignment_report: report)
      return { kind: "await_transfer" } unless repost.needed?

      entity, code = repost.target
      { kind: "repost", code: code, entity: entity&.name }
    end
  end
end
