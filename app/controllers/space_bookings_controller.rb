# Les locations d'espaces d'avant les séjours, sur les mêmes écrans que
# `BookingsController`.
class SpaceBookingsController < InertiaController
  before_action { @home_view = true }

  def index
    render_list(with_places(SpaceBooking.unscoped.current_and_future), past: false)
  end

  def past
    render_list(with_places(SpaceBooking.past).paginate(page: params[:page], per_page: 40), past: true)
  end

  def show
    render inertia: "bookings/show", props: Bookings::SheetProps.new(view: helpers).to_h(SpaceBooking.unscoped.find(params[:id]))
  end

  # Voir `BookingsController#edit`.
  def edit
    space_booking = SpaceBooking.find(params[:id])
    return redirect_to(edit_stay_path(space_booking.stay)) if space_booking.stay

    redirect_to space_booking_path(space_booking),
                alert: "Cette résa d'espace n'est plus rattachée à un séjour — relancer rake stays:backfill_missing."
  end

  def destroy
    space_booking = SpaceBooking.find(params[:id])
    space_booking.soft_delete!(validate: false)
    space_booking.create_activity(:destroy)
    redirect_to space_bookings_url, status: :see_other, notice: "La réservation a été supprimée."
  end

  private

  def with_places(scope) = scope.includes(:stay, space_reservations: :space)

  def render_list(space_bookings, past:)
    render inertia: "bookings/index", props: Bookings::ListProps.new(view: helpers).to_h(space_bookings, kind: "space", past: past)
  end
end
