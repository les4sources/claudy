# Une prestation relevée (epic #244, phase 3) : une activité tenue OU un service
# de cuisine (Michael, 2026-12-29), jamais les deux.
#
# `experience_booking_id` et `meal_order_id` sont UNIQUES en base : une prestation n'est relevée
# qu'une fois. C'est l'invariant qui empêche de payer deux fois le même travail,
# et il tient au niveau de la base — pas seulement dans le service qui génère.
class CarrierStatementLine < ApplicationRecord
  belongs_to :carrier_statement
  belongs_to :experience_booking, optional: true
  belongs_to :meal_order, optional: true

  has_paper_trail

  monetize :fee_cents

  validates :fee_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :experience_booking_id, uniqueness: { message: "cette prestation est déjà relevée" }, allow_nil: true
  validates :meal_order_id, uniqueness: { message: "ce service est déjà relevé" }, allow_nil: true
  validate :exactly_one_source

  scope :meals, -> { where.not(meal_order_id: nil) }
  scope :activities, -> { where.not(experience_booking_id: nil) }
  scope :chronological, -> { order(Arel.sql("occurred_on NULLS LAST"), :id) }

  def display_label = label.presence || (meal? ? meal_order&.label : experience_booking&.experience&.name).to_s
  def meal? = meal_order_id.present?

  # La part du porteur quand une société le paie : 30/40 du montant facturé.
  def person_share_cents
    billed = Pricing::Catalog.activity_carrier_hourly_cents(on: occurred_on)
    return fee_cents.to_i unless billed.positive?

    (fee_cents.to_i * Pricing::Catalog.activity_carrier_person_hourly_cents(on: occurred_on).to_r / billed).round
  end

  # Le montant se corrige sur la prestation, qui reste la source : la ligne et
  # le total du brouillon suivent.
  def correct_fee!(cents)
    return experience_booking.update!(carrier_fee_cents: cents) unless meal?

    meal_order.update!(cook_fee_cents: cents, skip_notifications: true)
  end

  private

  def exactly_one_source
    return if [experience_booking || experience_booking_id, meal_order || meal_order_id].compact.one?

    errors.add(:base, "Une ligne de relevé paie une activité ou un service de cuisine.")
  end
end
