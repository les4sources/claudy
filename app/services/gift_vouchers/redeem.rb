module GiftVouchers
  # Payer avec un bon cadeau (Michael, 2026-11-29, lot 2) : un séjour ou un pack
  # de coworking. Tout ou rien, dans une transaction :
  #
  #   1. un `Payment` encaissé, moyen `gift_voucher`, sur ce que le bon paie :
  #      le séjour voit son reste dû baisser comme pour un virement ;
  #   2. l'utilisation (`GiftVoucherRedemption`), qui fait baisser le solde du bon ;
  #   3. une écriture d'opérations diverses de la Fondation : la dette du bon
  #      (489100) au débit, les recettes au crédit. C'est ICI que le bon devient
  #      une recette, jamais à la vente.
  #
  # Un bon ne paie jamais les repas, le bar ni les Pizza Party : le montant est
  # plafonné à `Stay#gift_voucher_redeemable_cents`, et la ventilation des
  # recettes laisse les repas de côté (`VentilateStay`, `gift_voucher: true`).
  class Redeem < ServiceBase
    class Refused < StandardError; end

    LEGAL_ENTITY = Accounting::PostCarrierStatement::DEFAULT_ENTITY
    # Le coworking n'a pas de nature de recette à lui : c'est une salle.
    COWORKING_CATEGORY = "spaces".freeze

    attr_reader :redemption

    # `amount_cents` vide = tout ce que le bon peut payer ici.
    def initialize(voucher:, stay: nil, coworking_pack: nil, amount_cents: nil, user: nil, on: Date.current)
      @voucher = voucher
      @stay = stay
      @pack = coworking_pack
      @amount_cents = amount_cents.presence&.to_i
      @user = user
      @on = on
    end

    def run
      catch_error(context: { gift_voucher: @voucher&.id, stay: @stay&.id, coworking_pack: @pack&.id }) { redeem }
    end

    def run!
      redeem
    end

    # Ce que le bon peut payer ici, au plus.
    def self.max_cents(voucher:, stay: nil, coworking_pack: nil)
      cible = stay ? stay.gift_voucher_redeemable_cents : coworking_pack.gift_voucher_redeemable_cents
      [voucher.balance_cents, cible].min.clamp(0..)
    end

    private

    def redeem
      raise Refused, "Choisis un séjour ou un pack de coworking." unless @stay.present? ^ @pack.present?

      ApplicationRecord.transaction do
        @voucher.lock!
        check!
        payment = create_payment!
        @redemption = GiftVoucherRedemption.create!(
          gift_voucher: @voucher, stay: @stay, coworking_pack: @pack, payment_id: payment.id,
          amount_cents: amount, redeemed_on: @on, user: @user, ventilation: ventilation_hash
        )
        entry = post_entry!
        @redemption.update!(journal_entry: entry)
        @stay&.set_payment_status
        drop_awaited_pack_payments
      end
      @redemption
    end

    def check!
      unless @voucher.usable?(@on)
        raise Refused, "Le bon #{@voucher.code} n'est pas utilisable : #{@voucher.status_label.downcase}."
      end
      max = self.class.max_cents(voucher: @voucher, stay: @stay, coworking_pack: @pack)
      if max <= 0
        raise Refused, @stay ? "Il ne reste rien à payer avec un bon sur ce séjour (les repas, le bar et les " \
                               "Pizza Party ne se paient pas avec un bon)." : "Ce pack de coworking est déjà payé."
      end
      return if amount.positive? && amount <= max

      raise Refused, "Le bon peut payer au plus #{GiftVoucher.amount_label(max)} ici."
    end

    def amount
      @amount ||= @amount_cents || self.class.max_cents(voucher: @voucher, stay: @stay, coworking_pack: @pack)
    end

    def create_payment!
      Payment.create!(stay: @stay, coworking_pack: @pack, amount_cents: amount, payment_method: Payment::GIFT_VOUCHER_METHOD,
                      status: "paid", paid_on: @on)
    end

    # Les recettes que le bon paie, nature par nature.
    def revenue_lines
      @revenue_lines ||= if @stay
                           begin
                             Finance::VentilateStay.new(stay: @stay, amount_cents: amount, gift_voucher: true).run!
                           rescue Finance::VentilateStay::EmptyQuote
                             [fallback_line("lodging")]
                           end
                         else
                           [fallback_line(COWORKING_CATEGORY)]
                         end
    end

    def fallback_line(category)
      mapping = RevenueMapping.find_by(category: category) || RevenueMapping.find_by(category: "lodging")
      raise Finance::VentilateStay::MissingMapping, "Aucun compte de recette pour « #{category} »." if mapping.nil?

      Finance::VentilateStay::Line.new(category: mapping.category, label: "#{mapping.category_label} — #{target_label}",
                                       amount_cents: amount, general_account: mapping.general_account,
                                       team: Team.accueil || mapping.team)
    end

    def ventilation_hash
      return {} unless @stay

      revenue_lines.each_with_object(Hash.new(0)) do |ligne, total|
        total[Finance::VentilateStay.coverage_key(ligne.category, ligne.general_account)] += ligne.amount_cents
      end
    end

    def post_entry!
      Accounting::PostDocument.new(
        legal_entity: legal_entity, journal: "misc", entry_date: @on, source: @redemption,
        label: "Bon cadeau #{@voucher.code} utilisé — #{target_label}",
        whodunnit: @user&.email,
        lines: [{ account: GiftVoucher::LIABILITY_ACCOUNT_CODE, debit_cents: amount,
                  label: "Bon cadeau #{@voucher.code}" }] +
               revenue_lines.map do |ligne|
                 { account: ligne.general_account, credit_cents: ligne.amount_cents, team: ligne.team, label: ligne.label }
               end
      ).run!
    end

    # Un pack réglé par virement ou en liquide naît avec un paiement en
    # attente. Payé en entier par le bon, ce paiement attendu n'a plus d'objet.
    def drop_awaited_pack_payments
      return unless @pack && @pack.gift_voucher_redeemable_cents.zero?

      @pack.payments.pending.each { |attendu| attendu.soft_delete!(validate: false) }
    end

    def target_label = @stay ? "séjour ##{@stay.id}" : "coworking ##{@pack.id}"

    def legal_entity
      LegalEntity.find_by(name: LEGAL_ENTITY) || LegalEntity.actives.ordered.first ||
        raise(Refused, "Aucune entité juridique pour passer l'écriture du bon.")
    end
  end
end
