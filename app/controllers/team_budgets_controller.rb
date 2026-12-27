# Le budget annuel d'un pôle (Michael, 2026-10-18) : deux montants par année
# civile, saisis depuis la page du pôle et relus en tête de celle-ci.
class TeamBudgetsController < InertiaController
  include SettingsReactScreen

  before_action :set_team_and_budget

  # Un budget neuf part du réel de l'année d'avant : on corrige des chiffres
  # plutôt que de les inventer. Le formulaire le dit.
  def edit
    if detailed?
      return redirect_to team_path(@team, year: @budget.year),
                         notice: "Le budget #{@budget.year} de ce pôle est détaillé : il se modifie dans Comptabilité › Budget."
    end

    if @budget.new_record?
      reference = Teams::Accounts.new(team: @team, year: @budget.year - 1).own_totals
      @budget.revenue_cents = reference.revenue_cents.clamp(0, nil)
      @budget.expense_cents = reference.expense_cents.clamp(0, nil)
    end
    render inertia: Settings::TeamProps.new(view: helpers).budget(@team, @budget, reference: reference)
  end

  def update
    if @budget.update(budget_params)
      redirect_to team_path(@team, year: @budget.year), notice: "Budget #{@budget.year} du pôle enregistré."
    else
      refuse(@budget, edit_team_budget_path(@team, @budget.year))
    end
  end

  private

  # Les lignes du budget détaillé priment : deux montants saisis ici seraient
  # ignorés par la page du pôle.
  def detailed? = @team.budget_lines.for_year(@budget.year).exists?

  def set_team_and_budget
    @team = Team.find(params[:team_id])
    year = params[:id].to_i
    raise ActiveRecord::RecordNotFound unless (2000..2100).cover?(year)

    @budget = @team.team_budgets.find_or_initialize_by(year: year)
  end

  def budget_params
    params.require(:team_budget).permit(:revenue, :expense, :notes)
  end

  # Le budget se lit et se fixe côté Organisation, avec la page du pôle.
  def set_presenters
    @organisation_view = true
  end
end
