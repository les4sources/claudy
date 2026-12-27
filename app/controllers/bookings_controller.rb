# Les réservations d'hébergement d'avant les séjours : on les consulte, on ne les
# crée ni ne les modifie plus d'ici. Le séjour est le seul point d'entrée (epic
# #81, issue #99), paiements compris.
class BookingsController < InertiaController
  before_action { @home_view = true }

  def index
    render_list(with_places(Booking.unscoped.current_and_future), past: false)
  end

  def past
    render_list(with_places(Booking.past).paginate(page: params[:page], per_page: 40), past: true)
  end

  def show
    render inertia: Bookings::SheetProps.new(view: helpers).to_h(Booking.unscoped.find(params[:id]))
  end

  # Un vieux favori ou un lien d'email arrive sur le formulaire du séjour. Cas
  # résiduel (séjour supprimé à la main) : la fiche, avec une alerte.
  def edit
    booking = Booking.find(params[:id])
    return redirect_to(edit_stay_path(booking.stay)) if booking.stay

    redirect_to booking_path(booking), alert: "Ce booking n'est plus rattaché à un séjour — relancer rake stays:backfill_missing."
  end

  def destroy
    booking = Booking.find(params[:id])
    booking.soft_delete!(validate: false)
    booking.create_activity(:destroy)
    redirect_to bookings_url, status: :see_other, notice: "La réservation a été supprimée."
  end

  private

  def with_places(scope) = scope.includes(:lodging, :stay, reservations: :room)

  def render_list(bookings, past:)
    render inertia: "bookings/index", props: Bookings::ListProps.new(view: helpers).to_h(bookings, kind: "lodging", past: past)
  end
end
