module GiftVouchers
  # Les bons cadeaux vus par l'équipe : la liste, la fiche d'un bon et la vente à
  # l'accueil (`gift_vouchers/index`, `show`, `new`). Statut et solde viennent du
  # modèle, qui les déduit des utilisations.
  class PageProps
    STATUS_KINDS = { "pending" => "wait", "active" => "ok", "used" => "off", "expired" => "off", "canceled" => "no" }.freeze

    def initialize(view:)
      @view = view
    end

    def index(vouchers)
      valid, others = vouchers.partition { |voucher| voucher.paid? && !voucher.expired? }
      {
        outstanding_cents: valid.sum(&:balance_cents),
        active_count: valid.size,
        pending_count: others.count { |voucher| !voucher.paid? },
        vouchers: vouchers.map { |voucher| row(voucher) },
        urls: { new: view.new_gift_voucher_path, public: view.public_gift_vouchers_path }
      }
    end

    def show(voucher)
      {
        voucher: row(voucher).merge(
          payment_method: voucher.payment_method_label,
          paid_on: (long_date(voucher.paid_at.to_date) if voucher.paid?),
          recipient_email: voucher.recipient_email.presence,
          delivery: delivery(voucher),
          message: voucher.message.presence,
          notes: voucher.notes.presence,
          stripe_id: voucher.stripe_payment_intent_id.presence
        ),
        validity_years: GiftVoucher::VALIDITY_YEARS,
        redemptions: voucher.redemptions.includes(:stay, :coworking_pack).ordered.map { |redemption| redemption_row(redemption) },
        urls: { index: view.gift_vouchers_path, destroy: view.gift_voucher_path(voucher),
                print: (view.public_gift_voucher_path(voucher.token) if voucher.paid?),
                mark_paid: (view.mark_paid_gift_voucher_path(voucher) unless voucher.paid?) }
      }
    end

    def new
      { min_euros: GiftVoucher::MIN_AMOUNT_EUROS, max_euros: GiftVoucher::MAX_AMOUNT_EUROS,
        urls: { submit: view.gift_vouchers_path, index: view.gift_vouchers_path } }
    end

    private

    attr_reader :view

    def row(voucher)
      {
        id: voucher.id,
        code: voucher.code,
        url: view.gift_voucher_path(voucher),
        amount_cents: voucher.amount_cents,
        balance_cents: (voucher.balance_cents if voucher.paid? && voucher.used_cents.positive?),
        buyer: { name: voucher.buyer_name, email: voucher.buyer_email },
        recipient: voucher.recipient_name.presence,
        scheduled_on: (long_date(voucher.send_on) if voucher.recipient_delivery_scheduled?),
        sold_on: long_date(voucher.created_at.to_date),
        online: voucher.online?,
        expires_on: (long_date(voucher.expires_on) if voucher.expires_on),
        status: { kind: STATUS_KINDS.fetch(voucher.status, "off"), label: voucher.status_label }
      }
    end

    # L'envoi direct à la personne, quand l'acheteur l'a demandé.
    def delivery(voucher)
      return unless voucher.sent_to_recipient?
      return "Parti le #{long_date(voucher.recipient_email_sent_at.to_date)}" if voucher.recipient_email_sent?

      "Programmé le #{long_date(voucher.send_on)}, vers 8h"
    end

    def redemption_row(redemption)
      { id: redemption.id, date: long_date(redemption.redeemed_on), target: redemption.target_label, amount: redemption.amount_label,
        stay: redemption.stay.present?,
        url: redemption.stay ? view.stay_path(redemption.stay) : view.coworking_pack_path(redemption.coworking_pack_id) }
    end

    def long_date(date) = view.l(date, format: "%-d %B %Y")
  end
end
