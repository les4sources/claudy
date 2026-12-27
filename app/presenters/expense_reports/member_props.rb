# Une note de frais telle que la voit le membre qui l'a remise (« Mes notes de
# frais » en React, pages `my_expense_reports/*`). Statuts et phrases viennent
# d'`ExpenseReportDecorator` ; les montants partent en centimes, la page les
# écrit avec `Money`.
module ExpenseReports
  class MemberProps
    def initialize(report:, view:)
      @report = report
      @view = view
    end

    # La ligne de la liste.
    def summary
      {
        id: report.id,
        title: report.title,
        details: [submitted, report.lines_summary, report.legal_entity&.name].compact.join(" · "),
        hint: report.status_hint,
        status: { kind: report.status_shape.to_s, label: report.status_label },
        total_cents: report.expense_lines.sum(&:amount_cents),
        url: view.my_expense_report_path(report),
        edit_url: (view.edit_my_expense_report_path(report) if can_edit?)
      }
    end

    # La fiche.
    def sheet
      lines = report.expense_lines.chronological.includes(:team, receipt_attachment: :blob).to_a
      summary.merge(
        mileage: report.mileage?,
        beneficiary: report.human&.name,
        iban: report.human&.iban.present? ? report.human.iban_masked : nil,
        entity: report.legal_entity&.name,
        submitted_on: long(report.submitted_on),
        processed_on: long(report.processed_on),
        paid_on: long(report.paid_on),
        notes: report.notes.presence,
        lines: lines.map { |line| line_props(line) },
        # Les tickets à numéroter et à déposer, tant que la compta ne l'a pas traitée.
        paper_tickets: report.recorded? ? lines.select(&:paper_receipt_label).map { |line| ticket_props(line) } : []
      )
    end

    # Le formulaire : les valeurs telles qu'elles se tapent.
    def form
      lines = report.expense_lines.to_a
      {
        id: report.id,
        title: report.title,
        mileage: report.mileage?,
        beneficiary: report.human&.name,
        human_id: report.human_id.to_s,
        legal_entity_id: report.legal_entity_id.to_s,
        submitted_on: report.submitted_on&.iso8601.to_s,
        notes: report.notes.to_s,
        lines: lines.map { |line| form_line(line) }
      }
    end

    private

    attr_reader :report, :view

    def can_edit? = report.editable? && view.section_writable?(:accounts)

    def submitted = report.submitted_on && "remise le #{long(report.submitted_on)}"

    def long(date) = date && I18n.l(date, format: "%-d %B %Y")

    def line_props(line)
      {
        id: line.id,
        date: long(line.spent_on),
        label: line.label,
        supplier: line.supplier_name.presence,
        team: line.team&.name,
        amount_cents: line.amount_cents,
        receipt: receipt_props(line)
      }
    end

    # Où est la pièce : déposée (`url`), sur papier (`number`), ou manquante. nil
    # pour un trajet, qui n'en a pas.
    def receipt_props(line)
      kind = line.doc_kind_label
      if line.receipt.attached?
        { label: kind || "Pièce", url: view.rails_blob_path(line.receipt, disposition: "inline") }
      elsif line.receipt_on_paper?
        { label: "#{kind || 'Pièce'} sur papier", number: line.paper_receipt_label }
      elsif !line.mileage?
        { label: "#{kind || 'Justificatif'} manquant", missing: true }
      end
    end

    def ticket_props(line)
      { number: line.paper_receipt_label, label: line.label, amount_cents: line.amount_cents }
    end

    def form_line(line)
      receipt = line.receipt if line.receipt.attached? && line.receipt.blob&.persisted?
      {
        id: line.id,
        spent_on: line.spent_on&.iso8601.to_s,
        label: line.label.to_s,
        supplier_name: line.supplier_name.to_s,
        amount: line.amount_in_euros.to_s,
        distance: line.distance_in_km.to_s,
        rate_cents: line.rate_cents_per_km,
        team_id: line.team_id.to_s,
        doc_kind: line.doc_kind.to_s,
        receipt_on_paper: line.receipt_on_paper?,
        receipt: receipt && { name: receipt.filename.to_s, url: view.rails_blob_path(receipt, disposition: "inline") }
      }
    end
  end
end
