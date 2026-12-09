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
class MyExpenseReportsController < BaseController
  # Lire ses notes, c'est son espace personnel ; les corriger, c'est le même
  # droit que les saisir (`Finance::ExpenseReportsController#new`).
  access_section :everyone
  access_section :accounts, only: %i[edit update destroy]

  before_action :get_report, only: %i[show edit update destroy]
  before_action :require_editable, only: %i[edit update destroy]

  breadcrumb "Mes notes de frais", :my_expense_reports_path, match: :exact

  def index
    @human = current_user.linked_human
    reports = @human ? ExpenseReport.for_human(@human.id).includes(:expense_lines, :legal_entity).recent_first.to_a : []
    @reports = ExpenseReportDecorator.decorate_collection(reports)
    @open_reports, @closed_reports = @reports.partition { |report| report.recorded? || report.processing? }
    # Ce que la maison lui doit encore : ce qu'il a avancé, pas encore remboursé.
    @owed_cents = @open_reports.sum { |report| report.expense_lines.sum(&:amount_cents) }
    render new_interface_view? ? "my_expense_reports/v2/index" : "my_expense_reports/index"
  end

  def show
    breadcrumb @report.display_reference, my_expense_report_path(@report), match: :exact
    @lines = @report.expense_lines.chronological.includes(:team)
  end

  def edit
    breadcrumb @report.display_reference, my_expense_report_path(@report), match: :exact
    @report.expense_lines.build(spent_on: Date.current) if @report.expense_lines.empty?
    load_form_collections
  end

  def update
    if @report.update(report_params)
      redirect_to my_expense_report_path(@report), notice: "Note mise à jour."
    else
      load_form_collections
      render :edit, status: :unprocessable_entity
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

    @report = ExpenseReport.for_human(human_id).includes(:expense_lines).find(params[:id]).decorate
  end

  def require_editable
    return if @report.editable?

    redirect_to my_expense_report_path(@report),
                alert: "Cette note n'est plus modifiable : la compta l'a déjà traitée."
  end

  def load_form_collections
    @entities = LegalEntity.actives.ordered
    @teams = Team.ordered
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

  def new_interface_view? = current_user&.new_interface?

  # Même barre que le tableau de bord : c'est l'espace du membre.
  def set_presenters
    @projects_view = true
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "dashboard",
      controller_name: controller_name,
      action_name: action_name,
      view_context: view_context
    )
  end
end
