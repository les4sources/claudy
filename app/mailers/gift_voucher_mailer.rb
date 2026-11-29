# Le bon cadeau, envoyé à l'acheteur dès qu'il est payé (Michael, 2026-11-29).
# Au tutoiement, comme tout texte adressé aux clients des 4 Sources. La copie
# cachée par défaut (ApplicationMailer) prévient l'équipe de chaque vente.
class GiftVoucherMailer < ApplicationMailer
  def purchased(voucher)
    @voucher = voucher
    @voucher_url = public_gift_voucher_url(voucher.token)
    @send_label = voucher.send_on_label
    pour = voucher.recipient_name.present? ? " pour #{voucher.recipient_name}" : ""

    mail(to: voucher.buyer_email, subject: "Ton bon cadeau#{pour} est prêt · Les 4 Sources")
  end

  # Le bon, chez la personne qui le reçoit, à la date choisie par l'acheteur.
  def offered(voucher)
    @voucher = voucher
    @voucher_url = public_gift_voucher_url(voucher.token)
    @giver = voucher.buyer_name.to_s.split.first

    mail(to: voucher.recipient_email, subject: "#{@giver} t'offre un temps aux 4 Sources")
  end

  # L'acheteur est prévenu : le bon est bien parti chez la personne.
  def delivered(voucher)
    @voucher = voucher
    @voucher_url = public_gift_voucher_url(voucher.token)
    pour = voucher.recipient_name.presence || voucher.recipient_email

    mail(to: voucher.buyer_email, subject: "Ton bon cadeau est parti chez #{pour} · Les 4 Sources")
  end
end
