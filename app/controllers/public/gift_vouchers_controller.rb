# Bons cadeaux, côté client (Michael, 2026-11-29). Sans compte ni connexion :
# on choisit un montant, on paie sur Stripe, on reçoit le bon par email. Le bon
# lui-même s'ouvre par son jeton, comme la page d'un séjour.
class Public::GiftVouchersController < Public::BaseController
  layout "funnel"

  before_action :find_voucher, only: [:thanks, :show]
  before_action :set_snow, only: [:new, :create]

  def new
    @voucher = GiftVoucher.new(amount_cents: 100_00)
    @amount_choice = "100"
  end

  def create
    @amount_choice = voucher_params[:amount_choice].to_s
    @send_to_recipient = voucher_params[:send_to_recipient] == "1"
    service = GiftVouchers::StartOnlinePurchase.new(
      attributes: voucher_attributes,
      success_url: public_gift_voucher_thanks_url("TOKEN"),
      cancel_url: public_gift_vouchers_url
    )

    if service.run
      # Redirection externe : le formulaire porte `data-turbo=false`, sinon
      # Turbo Drive ne suit pas vers Stripe (leçon PR #104).
      redirect_to service.checkout_url, allow_other_host: true
    else
      @voucher = service.voucher
      flash.now[:alert] = if @voucher&.errors&.any?
                            "Vérifie le formulaire : #{@voucher.errors.full_messages.to_sentence}."
                          else
                            "Le paiement n'a pas pu démarrer. Réessaie dans un instant."
                          end
      render :new, status: :unprocessable_entity
    end
  end

  # Le retour de Stripe. Le webhook arrive souvent APRÈS le client : tant que
  # le bon n'est pas payé, la page dit qu'on confirme et se recharge seule.
  def thanks
  end

  # Le bon à imprimer. Un bon non payé ou annulé ne s'affiche pas : son code
  # ne vaut rien et ne doit pas circuler.
  def show
    return render(:unavailable, status: :not_found) unless @voucher.status.in?(%w[active used expired])

    render layout: "print"
  end

  private

  # La neige des fêtes, du 1er décembre au 6 janvier. `?neige=1` la montre
  # hors saison, hors production seulement (captures, essais).
  def set_snow
    @snow = GiftVoucher.festive_season? || (params[:neige] == "1" && !Rails.env.production?)
  end

  def find_voucher
    @voucher = GiftVoucher.find_by(token: params[:token].to_s)
    render_404 if @voucher.nil?
  end

  def voucher_params
    params.fetch(:gift_voucher, {}).permit(:amount_choice, :custom_amount, :buyer_name, :buyer_email,
                                           :recipient_name, :message, :send_to_recipient,
                                           :recipient_email, :send_on)
  end

  def voucher_attributes
    attributes = voucher_params.slice(:buyer_name, :buyer_email, :recipient_name, :message)
                               .merge(amount_cents: chosen_amount_cents)
    # Sans la case cochée, l'email et la date restent dans le formulaire mais
    # ne comptent pas.
    attributes.merge!(voucher_params.slice(:recipient_email, :send_on)) if @send_to_recipient
    attributes
  end

  def chosen_amount_cents
    euros = if @amount_choice == "other"
              voucher_params[:custom_amount].to_s.tr(",", ".").to_d
            else
              @amount_choice.to_d
            end
    (euros * 100).round.to_i
  rescue ArgumentError
    0
  end
end
