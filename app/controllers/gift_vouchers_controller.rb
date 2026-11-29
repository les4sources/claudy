# Bons cadeaux, côté équipe (Michael, 2026-11-29) : la liste des bons vendus,
# la vente à l'accueil, le virement reçu et l'annulation. Vit sous « Accueil »,
# à côté du Coworking. La vente en ligne : `Public::GiftVouchersController`.
class GiftVouchersController < BaseController
  before_action :get_voucher, only: [:show, :mark_paid, :destroy]

  breadcrumb "Bons cadeaux", :gift_vouchers_path, match: :exact

  def index
    @vouchers = GiftVoucher.ordered
    paid = @vouchers.select(&:paid?)
    @outstanding_cents = paid.reject(&:expired?).sum(&:balance_cents)
    @active_count = paid.count { |voucher| !voucher.expired? }
    @pending_count = @vouchers.count { |voucher| !voucher.paid? }
  end

  def show
    breadcrumb @voucher.code, gift_voucher_path(@voucher)
  end

  def new
    @voucher = GiftVoucher.new(payment_method: "cash", amount_cents: 50_00)
    @paid_now = true
  end

  def create
    @paid_now = params.dig(:gift_voucher, :paid_now) == "1"
    service = GiftVouchers::RecordDeskSale.new(attributes: voucher_attributes, paid_now: @paid_now)
    if service.run
      notice = service.voucher.paid? ? "Le bon #{service.voucher.code} est valable, il est parti par email." : "Le bon #{service.voucher.code} attend son virement."
      redirect_to gift_voucher_path(service.voucher), notice: notice
    else
      @voucher = service.voucher
      flash.now[:alert] = @voucher.errors.full_messages.to_sentence
      render :new, status: :unprocessable_entity
    end
  end

  # Le virement d'un bon vendu à l'accueil est arrivé : le bon devient valable
  # et part par email.
  def mark_paid
    GiftVouchers::MarkPaid.new(voucher: @voucher).run
    redirect_to gift_voucher_path(@voucher), notice: "Le bon est valable, il est parti par email à #{@voucher.buyer_email}."
  end

  def destroy
    # Un bon déjà utilisé ne s'annule pas d'un coup : son argent a payé des
    # séjours. On annule d'abord ses utilisations, depuis leur fiche.
    if @voucher.redemptions.exists?
      return redirect_to gift_voucher_path(@voucher),
                         alert: "Ce bon a déjà servi : annule d'abord ses utilisations, depuis la fiche du séjour ou du coworking."
    end

    @voucher.soft_delete!(validate: false)
    redirect_to gift_vouchers_path, notice: "Le bon #{@voucher.code} est annulé."
  end

  private

  def get_voucher
    @voucher = GiftVoucher.find(params[:id])
  end

  def voucher_attributes
    attributes = params.require(:gift_voucher).permit(:buyer_name, :buyer_email, :recipient_name, :message,
                                                      :payment_method, :notes, :amount_euros)
    euros = attributes.delete(:amount_euros).to_s.tr(",", ".")
    attributes.merge(amount_cents: (euros.to_d * 100).round.to_i)
  end

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(active_primary: "settings", active_secondary: "gift_vouchers")
    @home_view = true
  end
end
