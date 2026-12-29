module Kitchen
  # Inscrire dans Cuisine des services DÉJÀ servis, ou corriger ceux qui y sont
  # (Michael, 2026-12-29 : les repas de Stéphanie tenus dans une feuille).
  #
  # C'est de la tenue de registre, pas une commande :
  # - aucun email ne part ;
  # - le séjour ne bouge pas. Un repas rattaché s'ajouterait à son total, alors
  #   que le client a déjà payé, ou reçu sa facture à part. Quand c'est le cas,
  #   le total d'aujourd'hui devient son prix imposé ; si autre chose que le
  #   total bougeait quand même (dates, paiement), tout est refusé.
  #
  # Tout ou rien.
  class RecordPastMeals < ServiceBase
    class Refused < StandardError; end

    # `order` : le service à corriger, ou nil. `attributes` : ceux du modèle.
    Entry = Struct.new(:order, :attributes, keyword_init: true)

    attr_reader :orders, :frozen_stays

    def initialize(entries:, whodunnit: nil)
      @entries = entries
      @whodunnit = whodunnit
      @orders = []
      @frozen_stays = []
    end

    def run = catch_error(context: { count: @entries.size }) { record }
    def run! = record

    private

    def record
      PaperTrail.request(whodunnit: @whodunnit || "kitchen_past_meals") do
        ApplicationRecord.transaction do
          @orders = @entries.map { |entry| save!(entry) }
          @orders.filter_map(&:stay_id).uniq.each { |id| keep!(id) }
        end
      end
      @orders
    end

    def save!(entry)
      order = entry.order || MealOrder.new(status: "confirmed", validation: "accepted", origin: "reception")
      before[entry.attributes[:stay_id] || order.stay_id] ||= snapshot(entry.attributes[:stay_id] || order.stay_id)
      order.assign_attributes(entry.attributes)
      raise Refused, "Le #{order.date || 'service sans date'} n'est pas passé : commande-le normalement." unless order.past?

      order.skip_notifications = true
      order.save!
      order
    end

    # L'état de chaque séjour touché, lu avant la première écriture.
    def before = @before ||= {}

    def snapshot(stay_id)
      return if stay_id.blank?

      Stay.find(stay_id).slice(:total_amount_cents, :arrival_date, :departure_date, :payment_status)
    end

    def keep!(stay_id)
      stay = Stay.find(stay_id)
      stay.recompute_aggregates!
      total = before.fetch(stay_id)["total_amount_cents"].to_i
      if stay.total_amount_cents != total
        stay.update!(price_override_cents: total - stay.amount_beyond_override_cents)
        stay.recompute_aggregates!
        @frozen_stays << stay
      end
      stay.set_payment_status
      return if snapshot(stay_id) == before.fetch(stay_id)

      raise Refused, "Le séjour ##{stay_id} changerait (#{before.fetch(stay_id).to_h} → #{snapshot(stay_id).to_h}) : rien n'a été écrit."
    end
  end
end
