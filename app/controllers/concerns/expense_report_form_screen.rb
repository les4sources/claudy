# Le formulaire d'une note de frais en React (`components/expense_reports/ReportForm`),
# le même pour la compta et pour « Mes notes de frais » : ses choix, et ses
# erreurs rangées sur la bonne ligne. Le contrôleur dit ses `report_params`.
module ExpenseReportFormScreen
  private

  def report_form_choices
    {
      options: {
        entities: select_options(LegalEntity.actives.ordered, label: :name),
        teams: select_options(Team.ordered, label: :name),
        doc_kinds: ExpenseLine::DOC_KIND_LABELS.map { |value, label| { value: value, label: label } }
      },
      # Le barème du jour : le total d'une note de mission s'estime avec, et
      # chaque ligne fige le sien à l'enregistrement.
      rate_cents: Pricing::Catalog.mileage_per_km_cents,
      today: Date.current.iso8601
    }
  end

  def report_errors(report)
    { errors: ExpenseReports::LineErrors.new(report: report, submitted: submitted_lines).to_h }
  end

  # Les lignes dans l'ordre du formulaire : un tableau en JSON, un objet
  # indexé quand un fichier fait partir l'envoi en multipart.
  def submitted_lines
    lines = report_params[:expense_lines_attributes]
    return [] if lines.blank?

    lines.respond_to?(:values) ? lines.values : lines
  end
end
