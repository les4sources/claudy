# Souhait d'activité d'un séjour (Michael, 2026-12-22) : le groupe voudrait
# rencontrer les ânes mardi matin, à douze. Rien n'est réservé : Malau contacte
# d'abord le porteur, puis PLACE le souhait depuis la fiche séjour
# (`Stays::PlaceActivityWish`), ce qui crée la réservation confirmée.
#
# Un souhait ne compte ni dans le total ni dans l'agenda. Il redevient à placer
# si sa réservation est retirée ou refusée.
# == Schema Information
#
# Table name: stay_activity_wishes
#
#  id                    :bigint           not null, primary key
#  deleted_at            :datetime
#  notes                 :text
#  participants          :integer
#  starts_at             :string
#  wished_on             :date
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  experience_booking_id :bigint
#  experience_id         :bigint           not null
#  stay_id               :bigint           not null
#
# Indexes
#
#  index_stay_activity_wishes_on_deleted_at             (deleted_at)
#  index_stay_activity_wishes_on_experience_booking_id  (experience_booking_id)
#  index_stay_activity_wishes_on_experience_id          (experience_id)
#  index_stay_activity_wishes_on_stay_id                (stay_id)
#
# Foreign Keys
#
#  fk_rails_...  (experience_booking_id => experience_bookings.id) ON DELETE => nullify
#  fk_rails_...  (experience_id => experiences.id)
#  fk_rails_...  (stay_id => stays.id)
#
class StayActivityWish < ApplicationRecord
  belongs_to :stay
  belongs_to :experience
  belongs_to :experience_booking, optional: true

  has_paper_trail
  has_soft_deletion default_scope: true

  validates :participants, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true

  scope :ordered, -> { order(Arel.sql("wished_on IS NULL, wished_on"), :starts_at, :id) }
  # Ce qui reste à faire : jamais placé, ou placé puis retiré.
  scope :to_place, -> {
    left_joins(:experience_booking)
      .where("experience_bookings.id IS NULL OR experience_bookings.status IN (?)", %w[cancelled refused])
  }

  # `Experience` masque ses fiches supprimées : le souhait, lui, reste lisible.
  def name = experience&.name || "Activité supprimée"

  def price
    return nil if experience.nil? || participants.nil?

    Money.new(Pricing::ExperienceLine.amount_cents(experience, participants: participants))
  end
end
