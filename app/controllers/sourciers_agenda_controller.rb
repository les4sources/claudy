# L'agenda des Sourciers (Michael 2026-11-29) : les rassemblements, chantiers et
# moments de gouvernance, avec les cycles, en planning mural de trois mois à
# partir du mois demandé (Michael, 2026-12-22). Écran React
# (`Agenda::QuarterProps`), à part de l'agenda du Pôle Accueil.
class SourciersAgendaController < InertiaController
  access_section :calendar

  def show
    date = params[:date] ? Date.parse(params[:date]) : Date.current
    range = Agenda::GatheringQuarter.range(date)
    gatherings = GatheringDecorator.decorate_collection(
      Gathering.includes(:gathering_category, :rich_text_notes).between_times(range.first.beginning_of_day - 7.days, range.last.end_of_day + 7.days)
    )
    quarter = Agenda::GatheringQuarter.new(first: date, gatherings: gatherings, cycles: Cycle.overlapping(range.first, range.last))

    render inertia: Agenda::QuarterProps.new(quarter: quarter, categories: GatheringCategory.ordered.to_a, view: helpers).to_h
  rescue Date::Error
    redirect_to sourciers_agenda_path
  end
end
