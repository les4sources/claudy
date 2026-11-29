module GiftVouchers
  # Un bon devient payé : par le webhook Stripe (vente en ligne) ou par l'équipe
  # (virement reçu pour un bon vendu à l'accueil). Le bon part alors à
  # l'acheteur par email, une seule fois.
  class MarkPaid < ServiceBase
    # Le `client_reference_id` d'une session Stripe de bon cadeau. Les séjours y
    # mettent l'uuid d'un `Payment` ; le préfixe distingue sans ambiguïté.
    PREFIX = "bon_cadeau:".freeze

    def self.client_reference(voucher) = "#{PREFIX}#{voucher.token}"

    def self.voucher_for_reference(reference)
      token = reference.to_s.delete_prefix(PREFIX) if reference.to_s.start_with?(PREFIX)
      GiftVoucher.find_by(token: token) if token.present?
    end

    def initialize(voucher:, at: Time.current, stripe_checkout_session_id: nil, stripe_payment_intent_id: nil)
      @voucher = voucher
      @at = at
      @stripe = { stripe_checkout_session_id: stripe_checkout_session_id,
                  stripe_payment_intent_id: stripe_payment_intent_id }
    end

    def run
      return true if @voucher.paid?

      @voucher.mark_paid!(at: @at, **@stripe)
      send_purchase_email
      true
    end

    private

    def send_purchase_email
      return if @voucher.purchase_email_sent_at.present?

      GiftVoucherMailer.purchased(@voucher).deliver_later
      @voucher.update_column(:purchase_email_sent_at, Time.current)
    end
  end
end
