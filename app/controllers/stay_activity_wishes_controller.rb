# Souhaits d'activités d'un séjour (Michael, 2026-12-22), depuis la fiche :
# noter un souhait, le placer une fois le porteur d'accord, ou le retirer.
class StayActivityWishesController < BaseController
  include StayActivityPanels

  before_action :set_stay
  before_action :set_wish, only: %i[place destroy]

  def create
    wish = @stay.activity_wishes.new(wish_params)

    if wish.save
      respond(notice: "Souhait « #{wish.name} » noté. Place-le quand le porteur est d'accord.")
    else
      respond(alert: wish.errors.full_messages.to_sentence)
    end
  end

  def place
    service = Stays::PlaceActivityWish.new(wish: @wish)
    placed = service.run(date: wish_params[:wished_on], starts_at: wish_params[:starts_at],
                         participants: wish_params[:participants], performed_by_id: params[:performed_by_id])
    return respond(alert: service.error_message(default: "Impossible de placer l'activité.")) unless placed

    notice = "Activité « #{@wish.name} » placée et confirmée."
    notice += service.notify_customer? ? " Le client est prévenu." : " Le client n'est pas prévenu."
    respond(notice: notice)
  end

  def destroy
    @wish.soft_delete!(validate: false)
    respond(notice: "Souhait « #{@wish.name} » retiré.")
  end

  private

  def set_stay
    @stay = Stay.find(params[:stay_id])
  end

  def set_wish
    @wish = @stay.activity_wishes.find(params[:id])
  end

  def wish_params
    params.fetch(:stay_activity_wish, {}).permit(:experience_id, :participants, :wished_on, :starts_at, :notes)
  end

  def respond(notice: nil, alert: nil)
    respond_to do |format|
      format.turbo_stream { render_stay_panels(@stay, notice: notice, alert: alert, status: alert ? :unprocessable_entity : :ok) }
      format.html { redirect_to stay_path(@stay), notice: notice, alert: alert }
    end
  end

  # Même menu que la fiche séjour.
  def set_presenters; end
end
