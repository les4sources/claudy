# Une réservation lue dans le calendrier .ics d'une annonce Airbnb (Michael,
# 2026-12-27). C'est le reflet d'Airbnb, jamais un séjour : elle n'occupe aucune
# chambre. L'agenda la montre à côté des séjours pour voir d'un coup d'œil ce
# qui n'a pas encore été encodé (`Agenda::AirbnbLine`).
#
# Écrite par `Airbnb::SyncLodging` seulement. Airbnb ne donne ni nom ni montant.
# == Schema Information
#
# Table name: airbnb_reservations
#
#  id          :bigint           not null, primary key
#  code        :string
#  from_date   :date             not null
#  to_date     :date             not null
#  url         :string
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  external_id :string           not null
#  lodging_id  :bigint           not null
#
# Indexes
#
#  index_airbnb_reservations_on_from_date                   (from_date)
#  index_airbnb_reservations_on_lodging_id                  (lodging_id)
#  index_airbnb_reservations_on_lodging_id_and_external_id  (lodging_id,external_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (lodging_id => lodgings.id)
#
class AirbnbReservation < ApplicationRecord
  belongs_to :lodging

  validates :external_id, :from_date, :to_date, presence: true

  # Celles dont une nuit tombe entre ces deux jours.
  scope :between, ->(first, last) { where("from_date <= ? AND to_date > ?", last, first) }
end
