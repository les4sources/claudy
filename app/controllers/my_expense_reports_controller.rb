# Mes notes de frais et de mission (Michael, 2026-12-09).
#
# Un membre savait rentrer une note depuis son tableau de bord, mais ne la
# retrouvait plus : la liste et la fiche vivent en Comptabilité, réservée aux
# Administratifs. Ici, chacun voit les SIENNES — celles dont il est le
# bénéficiaire, par le membre rattaché à son compte —, leur statut, et corrige
# celles que la compta n'a pas encore traitées.
#
# Ce qu'il peut y faire suit le statut, comme en Comptabilité : une note
# `recorded` se modifie et se supprime ; passée en traitement, elle porte une
# pièce comptable et ne bouge plus. Le bénéficiaire ne se change pas ici : la
# note quitterait la liste de qui l'a remise.
#
# Écrans React (pages `my_expense_reports/*`) ; les données viennent
# d'`ExpenseReports::MemberProps`.
class MyExpenseReportsController < InertiaController
  # Lire ses notes, c'est son espace personnel ; les corriger, c'est le même
  # droit que les saisir (`Finance::ExpenseReportsController#new`).
  access_section :everyone
  access_section :accounts, only: %i[edit update destroy]

  before_action :set_navigation
  before_action :get_report, only: %i[show edit update destroy]
  before_action :require_editable, only: %i[edit update destroy]

  def index
    human = current_user.linked_human
    reports = human ? ExpenseReport.for_human(human.id).includes(:expense_lines, :legal_entity).recent_first.to_a : []
    open_reports, closed_reports = reports.partition { |report| report.recorded? || report.processing? }

    render inertia: {
      has_member: human.present?,
      open_reports: open_reports.map { |report| props_for(report).summary },
      closed_reports: closed_reports.map { |report| props_for(report).summary },
      new_urls: (new_urls(human) if human && helpers.section_writable?(:accounts))
    }
  end

  def show
    render inertia: {
      report: props_for(@report).sheet,
      thread: Comments::ThreadProps.new(commentable: @report, current_user: current_user, view: helpers).to_h,
      index_url: my_expense_reports_path
    }
  end

  def edit
    render inertia: {
      report: props_for(@report).form,
      options: {
        entities: select_options(LegalEntity.actives.ordered, label: :name),
        teams: select_options(Team.ordered, label: :name),
        doc_kinds: ExpenseLine::DOC_KIND_LABELS.map { |value, label| { value: value, label: label } }
      },
      # Le barème du jour : le total d'une note de mission s'estime avec, et
      # chaque ligne fige le sien à l'enregistrement.
      rate_cents: Pricing::Catalog.mileage_per_km_cents,
      today: Date.current.iso8601,
      url: my_expense_report_path(@report),
      index_url: my_expense_reports_path
    }
  end

  def update
    if @report.update(report_params)
      redirect_to my_expense_report_path(@report), notice: "Note mise à jour."
    else
      redirect_to edit_my_expense_report_path(@report),
                  inertia: { errors: ExpenseReports::LineErrors.new(report: @report, submitted: submitted_lines).to_h }
    end
  end

  def destroy
    @report.soft_delete!
    redirect_to my_expense_reports_path, notice: "Note supprimée."
  end

  private

  # Une note d'un autre membre n'existe pas pour ce compte : 404, pas 403, on
  # ne confirme pas qu'elle existe.
  def get_report
    human_id = current_user.human_id
    raise ActiveRecord::RecordNotFound if human_id.blank?

    @report = ExpenseReport.for_human(human_id).includes(:expense_lines).find(params[:id])
  end

  def require_editable
    return if @report.editable?

    redirect_to my_expense_report_path(@report),
                alert: "Cette note n'est plus modifiable : la compta l'a déjà traitée."
  end

  def props_for(report) = ExpenseReports::MemberProps.new(report: report.decorate, view: helpers)

  # La saisie d'une nouvelle note vit encore en Comptabilité (écran Slim).
  def new_urls(human)
    { expenses: new_finance_expense_report_path(kind: "expenses", human_id: human.id),
      mileage: new_finance_expense_report_path(kind: "mileage", human_id: human.id) }
  end

  # Ni bénéficiaire, ni type, ni compte de charge : ce que la personne corrige,
  # c'est ce qu'elle a dépensé, pas où la compta le range.
  def report_params
    params.require(:expense_report).permit(
      :legal_entity_id, :submitted_on, :notes,
      expense_lines_attributes: %i[id spent_on label supplier_name doc_kind amount_in_euros
                                   team_id distance_km distance_in_km
                                   position receipt receipt_on_paper _destroy]
    )
  end

  # Les lignes dans l'ordre du formulaire : un tableau en JSON, un objet
  # indexé quand un fichier fait partir l'envoi en multipart.
  def submitted_lines
    lines = report_params[:expense_lines_attributes]
    return [] if lines.blank?

    lines.respond_to?(:values) ? lines.values : lines
  end

  # L'espace du membre : même section de la coquille que son tableau de bord.
  def set_navigation
    @projects_view = true
  end
end
