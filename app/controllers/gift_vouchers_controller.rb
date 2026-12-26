# Bons cadeaux, côté équipe (Michael, 2026-11-29) : la liste des bons vendus,
# la vente à l'accueil, le virement reçu et l'annulation. Vit sous « Accueil »,
# à côté du Coworking. La vente en ligne : `Public::GiftVouchersController`.
class GiftVouchersController < InertiaController
  before_action :get_voucher, only: [:show, :mark_paid, :destroy]

  def index
    render inertia: page_props.index(GiftVoucher.ordered)
  end

  def show
    render inertia: page_props.show(@voucher)
  end

  def new
    render inertia: page_props.new
  end

  def create
    service = GiftVouchers::RecordDeskSale.new(attributes: voucher_attributes, paid_now: params.dig(:gift_voucher, :paid_now))
    if service.run
      voucher = service.voucher
      redirect_to gift_voucher_path(voucher),
                  notice: voucher.paid? ? "Le bon #{voucher.code} est valable, il est parti par email." : "Le bon #{voucher.code} attend son virement."
    else
      redirect_to new_gift_voucher_path, inertia: { errors: form_errors(service.voucher) }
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

  # Un message par champ. `amount_cents` se tape dans le champ « Montant ».
  def form_errors(voucher)
    voucher.errors.to_hash(true).to_h { |field, messages| [field == :amount_cents ? :amount_euros : field, messages.first] }
  end

  def page_props = GiftVouchers::PageProps.new(view: helpers)
end
