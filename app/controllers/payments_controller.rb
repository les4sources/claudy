# Le journal des paiements et la fiche d'un paiement, en React
# (`Payments::PageProps`). `new`, `edit` et leurs réponses Turbo servent encore
# la page d'une ancienne réservation (`bookings#show`), en fenêtre.
class PaymentsController < InertiaController
  before_action :get_booking, except: [:index, :show, :destroy]
  before_action :get_payment, only: [:show, :edit, :update, :destroy]
  before_action :ensure_frame_response, only: [:new, :edit]

  layout -> { %w[index show].include?(action_name) ? "application" : "modal" }

  def index
    render inertia: page_props.index(year: params[:annee])
  end

  def show
    render inertia: page_props.show(@payment)
  end

  def new
    @payment = @booking.payments.new(amount_cents: nil)
    if @booking.from_airbnb? || @booking.from_bookingdotcom?
      @payment.payment_method = Payment::OTA_METHOD
    end
  end

  def create
    service = Payments::CreateService.new(booking_id: @booking.id)
    respond_to do |format|
      if service.run(params)
        format.turbo_stream { @payment = PaymentDecorator.decorate(service.payment) }
        format.html { redirect_to booking_url(service.booking), notice: "Le paiement a été enregistré." }
        format.json { render :show, status: :created, location: service.payment }
      else
        format.html { 
          @payment = service.payment
          render :new, status: :unprocessable_entity 
        }
        format.json { render json: service.payment.errors, status: :unprocessable_entity }
      end
    end
  end

  def edit
  end

  def update
    service = Payments::UpdateService.new(payment_id: params[:id])
    respond_to do |format|
      if service.run(params)
        format.turbo_stream { @payment = PaymentDecorator.decorate(service.payment) }
        format.html { redirect_to booking_url(service.booking), notice: "Le paiement a été mis à jour." }
        format.json { render :show, status: :ok, location: service.payment }
      else
        format.html { 
          @payment = service.payment
          render :edit, status: :unprocessable_entity 
        }
        format.json { render json: service.payment.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    service = Payments::DestroyService.new(payment_id: @payment.id)
    if service.run
      respond_to do |format|
        format.turbo_stream { @payment = PaymentDecorator.decorate(service.payment) }
        format.html { redirect_to booking_url(@payment.booking), notice: "Le paiement a été supprimé." }
        format.json { head :no_content }
      end
    end
  end

  private

  def get_booking
    breadcrumb "Hébergements", :bookings_path, match: :exact
    @booking = Booking.find(params[:booking_id])
  end

  def get_payment
    @payment = Payment.find(params[:id])
  end

  def ensure_frame_response
    return unless Rails.env.development?
    redirect_to root_path unless turbo_frame_request?
  end

  def payment_params
    params
      .require(:payment)
      .permit(
        :amount, 
        :payment_method, 
        :status
      )
  end

  def page_props = Payments::PageProps.new(view: helpers)
end
