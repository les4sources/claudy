# Les frais fixes d'un événement (epic #245, phase 1). Ils se déduisent de la
# recette AVANT le partage avec les organisateurs.
#
# Quatre gestes (ajouter, modifier, retirer, reprendre une réservation
# d'espace), depuis l'onglet Comptabilité de l'événement où chacun revient.
class EventCostsController < InertiaController
  include SettingsReactScreen

  access_section :events
  before_action :set_event
  before_action :set_cost, only: %i[update destroy]

  def create
    save @event.event_costs.build(cost_params.merge(kind: "other"))
  end

  def update
    @cost.assign_attributes(cost_params)
    save @cost
  end

  def destroy
    @cost.soft_delete!(validate: false)
    redirect_to accounts_path, status: :see_other
  end

  # « Ajouter en frais » : la ligne reprend le prix PERSISTÉ de la réservation
  # d'espace, jamais un prix recalculé (règle Finances), et garde le lien vers
  # elle pour qu'on ne la compte pas deux fois.
  def from_space_booking
    booking = @event.space_bookings.find(params[:space_booking_id])
    @event.event_costs.create!(label: "Espace : #{booking_label(booking)}", amount_cents: booking.price_cents.to_i, kind: "space", source: booking)
    redirect_to accounts_path
  end

  private

  def set_event = @event = Event.find(params[:event_id])

  def set_cost = @cost = @event.event_costs.find(params[:id])

  def cost_params
    permitted = params.require(:event_cost).permit(:label, :amount, :amount_cents)
    amount = permitted.delete(:amount)
    permitted[:amount_cents] = euros_to_cents(amount) if amount.present?
    permitted
  end

  # Saisie en euros, virgule tolérée — c'est celle qu'on tape en français.
  def euros_to_cents(value)
    (value.to_s.strip.tr(",", ".").to_f * 100).round
  end

  def booking_label(booking)
    dates = [booking.from_date, booking.to_date].compact.map { |d| l(d, format: :short) }.uniq
    spaces = booking.spaces.map(&:name).uniq.join(", ")
    [spaces.presence, dates.join(" au ").presence].compact.join(", ").presence ||
      "réservation ##{booking.id}"
  end

  def save(cost)
    cost.save ? redirect_to(accounts_path) : refuse(cost, accounts_path)
  end

  def accounts_path = event_path(@event, tab: "comptabilite")
end
