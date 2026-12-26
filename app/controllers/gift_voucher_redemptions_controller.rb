# Payer avec un bon cadeau (Michael, 2026-11-29, lot 2), depuis la fiche d'un
# séjour (modale) ou d'un pack de coworking. Le travail est dans
# `GiftVouchers::Redeem` et `GiftVouchers::CancelRedemption` ; ce contrôleur
# retrouve le bon par son code et revient là d'où l'on vient.
class GiftVoucherRedemptionsController < BaseController
  include StaySheetResponse

  before_action :set_target

  def create
    voucher = GiftVoucher.find_by_typed_code(redemption_params[:code])
    return back_with(alert: "Aucun bon cadeau ne porte le code « #{redemption_params[:code]} ».") if voucher.nil?

    service = GiftVouchers::Redeem.new(voucher: voucher, stay: @stay, coworking_pack: @pack,
                                       amount_cents: amount_cents, user: current_user)
    if service.run
      back_with(notice: "Bon #{voucher.code} utilisé : #{service.redemption.amount_label}. " \
                        "Il lui reste #{voucher.reload.balance_label}.")
    else
      back_with(alert: service.error_message(default: "Le bon n'a pas pu être utilisé."))
    end
  end

  def destroy
    redemption = redemptions.find(params[:id])
    if GiftVouchers::CancelRedemption.new(redemption: redemption, user: current_user).run
      back_with(notice: "Utilisation annulée : #{redemption.amount_label} reviennent sur le bon #{redemption.gift_voucher.code}.")
    else
      back_with(alert: "L'utilisation n'a pas pu être annulée.")
    end
  end

  private

  def set_target
    if params[:stay_id]
      @stay = Stay.find(params[:stay_id])
    else
      @pack = CoworkingPack.find(params[:coworking_pack_id])
    end
  end

  def redemptions = (@stay || @pack).gift_voucher_redemptions

  def redemption_params
    params.fetch(:redemption, {}).permit(:code, :amount)
  end

  # Vide = tout ce que le bon peut payer ici.
  def amount_cents
    raw = redemption_params[:amount].to_s.tr(",", ".").strip
    return nil if raw.empty?

    (raw.to_d * 100).round.to_i
  rescue ArgumentError
    0
  end

  def back_with(**flash)
    @stay ? respond_with_sheet(@stay, **flash) : redirect_to(coworking_pack_path(@pack), **flash)
  end
end
