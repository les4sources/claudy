module GiftVouchers
  # Un bon vendu à l'accueil (liquide, virement, marché de Noël). Payé en
  # liquide, il est valable tout de suite et part par email ; payé par
  # virement, il attend que l'équipe marque le virement reçu.
  #
  # L'argent, lui, entre par la caisse ou la banque comme toute ligne de
  # trésorerie : on l'affecte au 489100 « Bons cadeaux à honorer » sur
  # « À affecter ».
  class RecordDeskSale < ServiceBase
    attr_reader :voucher

    def initialize(attributes:, paid_now:)
      @attributes = attributes
      @paid_now = ActiveModel::Type::Boolean.new.cast(paid_now)
    end

    def run
      @voucher = GiftVoucher.new(@attributes.merge(sale_channel: "desk"))
      if @voucher.payment_method == "card"
        @voucher.errors.add(:payment_method, "« carte » est réservé à la vente en ligne")
        return false
      end
      return false unless @voucher.save

      GiftVouchers::MarkPaid.new(voucher: @voucher).run if @paid_now
      true
    end
  end
end
