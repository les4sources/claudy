# Le bon cadeau, envoyé à l'acheteur dès qu'il est payé (Michael, 2026-11-29).
# Au tutoiement, comme tout texte adressé aux clients des 4 Sources. La copie
# cachée par défaut (ApplicationMailer) prévient l'équipe de chaque vente.
class GiftVoucherMailer < ApplicationMailer
  def purchased(voucher)
    @voucher = voucher
    @voucher_url = public_gift_voucher_url(voucher.token)
    pour = voucher.recipient_name.present? ? " pour #{voucher.recipient_name}" : ""

    mail(to: voucher.buyer_email, subject: "Ton bon cadeau#{pour} est prêt · Les 4 Sources")
  end
end
