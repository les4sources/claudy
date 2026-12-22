# L'agenda des Sourciers (Michael 2026-11-29) : les rassemblements, chantiers et
# moments de gouvernance, avec les bandeaux des cycles. Il partageait la page de
# l'agenda du Pôle Accueil derrière un bouton « Accueil | Sourciers » ; il a
# maintenant sa page à lui, parce que les deux agendas vont évoluer chacun de
# leur côté. Même droit d'accès qu'avant (`:calendar`).
class SourciersAgendaController < BaseController
  access_section :calendar

  def show
    @date = params[:date] ? Date.parse(params[:date]) : Date.current
    # Nouvelle interface : trois mois à partir de celui-ci ; ancienne : le mois.
    range = current_user.new_interface? ? Agenda::GatheringQuarter.range(@date) : @date.all_month
    @first = range.first.beginning_of_day - 7.days
    @last = range.last.end_of_day + 7.days
    @calendar_view = :organisation
    @cycles = Cycle.overlapping(@first.to_date, @last.to_date)
    @gatherings = GatheringDecorator.decorate_collection(
      Gathering.includes(:gathering_category).between_times(@first, @last)
    )
    @gathering_categories = GatheringCategory.ordered
    @quarter = Agenda::GatheringQuarter.new(first: @date, gatherings: @gatherings, cycles: @cycles) if current_user.new_interface?
  rescue Date::Error
    redirect_to sourciers_agenda_path
  end

  private

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "dashboard",
      controller_name: controller_name,
      action_name: action_name,
      view_context: view_context
    )
  end
end
