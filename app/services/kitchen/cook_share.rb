module Kitchen
  # Ce que la maison doit à la personne qui a cuisiné un service (Michael,
  # 2026-12-29 ; la règle tenue jusque-là dans une feuille de calcul) :
  #
  #   (prix client − consommables) × part de la cuisine
  #
  # Les consommables sont un forfait par personne, selon le type de service. Ce
  # que la règle laisse aux 4 Sources est leur marge. La règle se règle dans
  # Paramètres › Cuisine ; un montant posé sur la prestation (`cook_fee_cents`)
  # la remplace.
  #
  # Les REPAS sont toujours concernés. Un apéro ne l'est que si la cuisinière
  # des repas l'a préparé, un buffet jamais : ils sont faits par le collectif.
  # Un montant posé à la main vaut pour tous les types.
  class CookShare
    DEFAULT_PERCENT = 70
    DEFAULT_VAT_PERCENT = 21
    DEFAULT_CONSUMABLES_CENTS = { "repas" => 500, "gouter" => 150, "petit_dejeuner" => 300, "apero" => 150 }.freeze
    MEAL_KINDS = MealOrder::KIND_FAMILIES.select { |_, family| family == "repas" }.keys.freeze

    PERCENT_KEY = "kitchen.cook.percent".freeze
    VAT_KEY = "kitchen.cook.vat_percent".freeze

    class << self
      def percent = Setting.integer(PERCENT_KEY, default: DEFAULT_PERCENT)

      # La TVA que facture une société qui paie la personne à notre place.
      def vat_percent = Setting.integer(VAT_KEY, default: DEFAULT_VAT_PERCENT)

      def consumables_key(kind) = "kitchen.cook.consumables.#{kind}"

      def consumables_cents(kind)
        # L'ancienne formule trio : deux repas et un goûter.
        return (2 * consumables_cents("repas")) + consumables_cents("gouter") if kind.to_s == "trio"

        Setting.integer(consumables_key(kind), default: DEFAULT_CONSUMABLES_CENTS.fetch(kind.to_s, 0))
      end

      # Les services SERVIS qui peuvent devoir quelque chose à qui les a
      # préparés : passés, fermes, pas refusés, pas déjà réglés autrement.
      def served
        MealOrder.where(status: %w[requested confirmed]).where.not(validation: "refused")
                 .where.not(responsible_human_id: nil).where(cook_settled_on: nil).past
                 .where("meal_orders.cook_fee_cents IS NOT NULL OR meal_orders.kind IN (?)", MEAL_KINDS + ["apero"])
      end
    end

    def initialize(order)
      @order = order
    end

    def applies?
      return true if MEAL_KINDS.include?(@order.kind)

      @order.kind == "apero" && @order.responsible_human.present? &&
        @order.responsible_human == Config.default_human("repas")
    end

    def consumables_cents = self.class.consumables_cents(@order.kind) * @order.people.to_i

    # Ce que dit la règle, montant posé à la main ignoré.
    def rule_cents
      return 0 unless applies?

      base = [@order.price_cents.to_i - consumables_cents, 0].max
      (BigDecimal(base) * self.class.percent / 100).round
    end

    def imposed? = !@order.cook_fee_cents.nil?

    def fee_cents = imposed? ? @order.cook_fee_cents : rule_cents
  end
end
