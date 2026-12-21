# Écran d'exemple React (2026-12-15) : la preuve que le branchement Inertia
# marche de bout en bout, et le modèle à recopier pour un nouvel écran.
# Page : app/frontend/pages/react_example/show.tsx. Pas de `access_section` :
# réservé aux Sourciers, comme tout écran qui n'en déclare pas.
#
# La vitrine du socle (lot 0) est devenue le catalogue `/design-system`
# (DesignSystemController).
class ReactExampleController < InertiaController
  DAY_CHOICES = [7, 14, 30].freeze

  def show
    days = DAY_CHOICES.include?(params[:jours].to_i) ? params[:jours].to_i : 14
    stays = Stay.includes(:customer, stay_items: :bookable)
                .where(arrival_date: Date.current..(Date.current + days))
                .where.not(status: Stay::CANCELED_STATUSES + ["refused"])
                .order(:arrival_date, :id)
                .limit(50)

    render inertia: {
      days: days,
      day_choices: DAY_CHOICES,
      arrivals: stays.map { |stay| arrival_props(stay) }
    }
  end

  private

  def arrival_props(stay)
    kind, label = CommandPaletteHelper::STAY_STATUS_UI.fetch(stay.status.to_s, [:wait, stay.status.to_s.humanize])
    {
      id: stay.id,
      name: stay.customer&.display_name.presence || "Séjour ##{stay.id}",
      dates: helpers.command_stay_line(stay),
      status: { kind: kind.to_s, label: label },
      url: stay_path(stay)
    }
  end
end
