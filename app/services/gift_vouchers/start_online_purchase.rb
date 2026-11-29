module GiftVouchers
  # Achat en ligne d'un bon cadeau depuis la page publique /bons-cadeaux.
  #
  # Même chemin que l'achat d'un pack de coworking : le bon naît NON PAYÉ, le
  # client part sur Stripe Checkout, et c'est le webhook
  # `checkout.session.completed` qui le marque payé (`GiftVouchers::MarkPaid`).
  # Un bon abandonné au paiement reste en base, non payé, et ne vaut rien.
  #
  # Le montant vient du formulaire, mais il est borné par le modèle (20 à
  # 2 000 €) : Stripe n'encaisse jamais autre chose que ce que porte le bon.
  class StartOnlinePurchase < ServiceBase
    attr_reader :voucher, :checkout_url

    def initialize(attributes:, success_url:, cancel_url:)
      @attributes = attributes
      @success_url = success_url
      @cancel_url = cancel_url
      @report_errors = true
    end

    def run
      @voucher = GiftVoucher.new(@attributes.merge(sale_channel: "online", payment_method: "card"))
      return false unless @voucher.valid?

      catch_error(context: { buyer: @voucher.buyer_email, amount: @voucher.amount_cents }) do
        @voucher.save!
        @checkout_url = stripe_checkout.url
        @checkout_url.present?
      end
    end

    private

    def stripe_checkout
      StripeService.instance.create_checkout_session(
        client_reference_id: GiftVouchers::MarkPaid.client_reference(@voucher),
        success_url: @success_url.gsub("TOKEN", @voucher.token),
        cancel_url: @cancel_url,
        customer_email: @voucher.buyer_email,
        # Réconciliation : la catégorie range l'encaissement au passif (489100)
        # à la ventilation du versement, jamais en recette.
        category: GiftVoucher::STRIPE_CATEGORY,
        references: { "bon_cadeau_id" => @voucher.id, "code" => @voucher.code, "acheteur" => @voucher.buyer_name },
        item: {
          name: "Bon cadeau des 4 Sources · #{@voucher.amount_label}",
          description: description,
          amount: @voucher.amount_cents
        }
      )
    end

    def description
      pour = @voucher.recipient_name.present? ? "pour #{@voucher.recipient_name}, " : ""
      "Bon cadeau #{pour}valable #{GiftVoucher::VALIDITY_YEARS} ans au Domaine d'Ahinvaux"
    end
  end
end
