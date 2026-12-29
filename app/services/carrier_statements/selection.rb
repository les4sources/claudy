module CarrierStatements
  # Ce qu'un porteur a tenu et qui n'a pas encore été relevé (epic #244, phase 3).
  #
  # « Pas encore relevé » est la condition qui compte : une prestation relevée
  # une fois est payée une fois. La table des lignes porte un index UNIQUE sur
  # `experience_booking_id` — ce service évite simplement de proposer ce que cet
  # index refuserait.
  #
  # Depuis le 2026-12-29, aussi les services de cuisine servis (`meals`).
  class Selection
    attr_reader :human, :period_from, :period_to

    def initialize(human:, period_from: nil, period_to: nil)
      @human = human
      @period_from = period_from
      @period_to = period_to
    end

    # Une prestation à 0 € n'est rien à payer : retirée d'un relevé avec « Ne
    # pas payer » (`RemoveLine`), elle ne revient pas au suivant.
    def bookings
      @bookings ||= begin
        scope = ExperienceBooking.held
                                 .for_carrier(human)
                                 .where.not(id: already_reported_ids)
                                 .where("experience_bookings.carrier_fee_cents IS NULL OR experience_bookings.carrier_fee_cents <> 0")
                                 .includes(:experience_availability, experience_availability: :experience)
        scope = scope.where(experience_availabilities: { available_on: period_from.. }) if period_from
        scope = scope.where(experience_availabilities: { available_on: ..period_to }) if period_to
        scope.to_a.sort_by { |b| [b.experience_availability&.available_on || Date.new(0), b.id] }
      end
    end

    def meals
      @meals ||= begin
        scope = Kitchen::CookShare.served.where(responsible_human: human)
                                  .where.not(id: reported.meals.select(:meal_order_id))
                                  .includes(:responsible_human, stay: :customer)
        scope = scope.where(date: period_from..) if period_from
        scope = scope.where(date: ..period_to) if period_to
        scope.chronological.select { |order| order.cook_fee_effective_cents.positive? }
      end
    end

    def total_fee_cents
      bookings.sum { |b| b.carrier_fee_cents.to_i } + meals.sum(&:cook_fee_effective_cents)
    end

    def size = bookings.size + meals.size

    def any? = bookings.any? || meals.any?

    private

    # Jointure sur le relevé : le `default_scope` de soft-deletion s'applique,
    # donc les lignes d'un relevé supprimé ne bloquent rien. Le contrôleur les
    # détruit de toute façon — ceci est la ceinture, ça la bretelle.
    def already_reported_ids = reported.activities.select(:experience_booking_id)

    def reported = CarrierStatementLine.joins(:carrier_statement)
  end
end
