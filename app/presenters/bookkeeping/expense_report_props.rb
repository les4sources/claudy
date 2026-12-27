module Bookkeeping
  # Les notes de frais vues de la compta : la liste, et la fiche d'où elle
  # attribue comptes et pôles, traite, paie ou rejette. Ce que la fiche a en
  # commun avec celle du membre vient d'`ExpenseReports::MemberProps`.
  class ExpenseReportProps < BaseProps
    FILTERS = %i[status kind human_id from to].freeze
    VERSIONS_SHOWN = 8
    VERSION_LABELS = { "create" => "Encodée", "update" => "Modifiée", "destroy" => "Supprimée" }.freeze

    def index(reports, params)
      {
        reports: reports.map { |report| row(report) },
        totals: { count: reports.size, cents: reports.sum { |report| cents(report) },
                  to_pay_cents: reports.select(&:processing?).sum { |report| cents(report) } },
        filters: FILTERS.index_with { |name| params[name].to_s },
        choices: { statuses: choices(ExpenseReport::STATUS_LABELS), kinds: choices(ExpenseReport::KIND_LABELS), humans: records(Human.ordered_all) },
        urls: { index: view.finance_expense_reports_path, new_expenses: view.new_finance_expense_report_path(kind: "expenses"),
                new_mileage: view.new_finance_expense_report_path(kind: "mileage") }
      }
    end

    def form(report)
      member(report).form.merge(kind: report.kind, kind_label: report.kind_label)
    end

    def sheet(report)
      lines = report.expense_lines.chronological.includes(:general_account, :team, :purchase_invoice).index_by(&:id)
      shown = member(report).sheet
      {
        report: shown.except(:hint, :url, :edit_url, :details).merge(
          lines: shown[:lines].map { |line| line.merge(imputation(lines.fetch(line[:id]))) },
          stage: report.status, rejection_reason: report.rejection_reason.presence, settled_cents: report.settled_cents,
          editable: report.editable?, deletable: report.editable? || report.rejected?
        ),
        attribution: (attribution if report.recorded?),
        today: Date.current.iso8601,
        journal_entry: journal_entry(report.journal_entry),
        versions: report.versions.reverse.first(VERSIONS_SHOWN).map { |version| version_props(version) },
        # On n'interpelle que quelqu'un qui a un compte pour le lire.
        info_request: (report.human.name if report.human&.user.present?),
        urls: urls(report)
      }
    end

    private

    def member(report) = ExpenseReports::MemberProps.new(report: report.decorate, view: view)

    # Les lignes sont préchargées : pas de requête par note.
    def cents(report) = report.expense_lines.sum(&:amount_cents)

    def row(report)
      decorated = report.decorate
      { id: report.id, title: report.reference.presence || "Note ##{report.id}", kind: report.kind_label, beneficiary: report.human&.name,
        entity: report.legal_entity&.name, submitted_on: long_date(report.submitted_on), amount_cents: cents(report),
        lines: decorated.lines_summary, status: { kind: decorated.status_shape, label: report.status_label },
        url: view.finance_expense_report_path(report) }
    end

    # Le compte et le pôle d'une ligne, et la facture qu'elle règle.
    def imputation(line)
      invoice = line.purchase_invoice
      { account: line.general_account&.to_s, account_id: field(line.general_account_id), team_id: field(line.team_id),
        invoice: invoice && { label: "Règle la facture ##{invoice.id}", url: view.finance_purchase_invoice_path(invoice) } }
    end

    def attribution
      { accounts: records(ExpenseLine.assignable_accounts, :to_s), teams: records(Team.ordered) }
    end

    def journal_entry(entry)
      entry && { reference: entry.reference, journal: entry.journal_label, date: long_date(entry.entry_date),
                 lines: entry.journal_lines.size, url: view.finance_journal_entry_path(entry) }
    end

    def version_props(version)
      { id: version.id, label: VERSION_LABELS.fetch(version.event, version.event), at: I18n.l(version.created_at, format: "%-d %B %Y à %Hh%M"),
        author: version.whodunnit.presence }
    end

    def urls(report)
      { index: view.finance_expense_reports_path, show: view.finance_expense_report_path(report), edit: view.edit_finance_expense_report_path(report),
        process: view.start_processing_finance_expense_report_path(report), reject: view.reject_finance_expense_report_path(report),
        pay_in_cash: view.pay_in_cash_finance_expense_report_path(report), unprocess: view.unprocess_finance_expense_report_path(report) }
    end
  end
end
