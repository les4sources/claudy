module GiftVouchers
  # Le bon part directement chez la personne qui le reçoit, à la date choisie
  # par l'acheteur (Michael, 2026-11-29 : « le 24 décembre, par exemple »).
  # L'acheteur est prévenu que c'est parti.
  #
  # Appelé par `MarkPaid` quand la date est aujourd'hui, sinon chaque matin par
  # la tâche `gift_vouchers:send_scheduled` (cron Hatchbox). En production, la
  # file Active Job vit en mémoire : un envoi dans trois semaines ne peut pas
  # l'attendre là, d'où la tâche quotidienne et sa colonne verrou.
  class DeliverToRecipient < ServiceBase
    def initialize(voucher:)
      @voucher = voucher
    end

    def run
      return false unless deliverable?

      GiftVoucherMailer.offered(@voucher).deliver_later
      GiftVoucherMailer.delivered(@voucher).deliver_later
      @voucher.update_column(:recipient_email_sent_at, Time.current)
      true
    end

    private

    def deliverable?
      @voucher.paid? && @voucher.status == "active" &&
        @voucher.sent_to_recipient? && !@voucher.recipient_email_sent?
    end
  end
end
