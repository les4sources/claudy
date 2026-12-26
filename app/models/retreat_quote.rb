# Un devis de mise au vert (Michael, 2026-12-22) ou de stage (2026-12-26,
# `kind: "workshop"`) : le client garde son prix en
# PDF au lieu d'envoyer sa demande tout de suite. Il ne réserve RIEN ; `stay` est
# le séjour né ensuite de ce devis.
#
# `document` fige ce que dit le PDF (`Retreats::QuoteDocument`) : un tarif qui
# change ne réécrit pas un devis déjà remis. `choices` rouvre le formulaire.
# == Schema Information
#
# Table name: retreat_quotes
#
#  id           :bigint           not null, primary key
#  choices      :jsonb            not null
#  document     :jsonb            not null
#  email        :string           not null
#  issued_on    :date             not null
#  kind         :string           default("retreat"), not null
#  number       :string           not null
#  organization :string           not null
#  token        :string           not null
#  valid_until  :date             not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  stay_id      :bigint
#
# Indexes
#
#  index_retreat_quotes_on_number   (number) UNIQUE
#  index_retreat_quotes_on_stay_id  (stay_id)
#  index_retreat_quotes_on_token    (token) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (stay_id => stays.id) ON DELETE => nullify
#
class RetreatQuote < ApplicationRecord
  VALIDITY_DAYS = 30
  # Chaque sorte de devis a sa série de numéros.
  PREFIXES = { "retreat" => "MV", "workshop" => "ST" }.freeze

  belongs_to :stay, optional: true

  validates :organization, :email, presence: true
  validates :kind, inclusion: { in: PREFIXES.keys }

  before_validation :assign_dates_and_token, on: :create
  before_create :assign_number

  def expired?(on = Date.current) = valid_until < on
  def filename = "devis-#{number}-les-4-sources.pdf"
  def to_param = token

  private

  def assign_dates_and_token
    self.token ||= SecureRandom.urlsafe_base64(24)
    self.issued_on ||= Date.current
    self.valid_until ||= issued_on + VALIDITY_DAYS
  end

  # « MV-2026-001 », « ST-2026-001 », sans trou ni doublon : deux devis simultanés attendent leur
  # tour (le verrou tombe avec la transaction de l'enregistrement).
  def assign_number
    self.class.connection.execute("LOCK TABLE retreat_quotes IN SHARE ROW EXCLUSIVE MODE")
    prefix = "#{PREFIXES.fetch(kind)}-#{issued_on.year}-"
    last = self.class.where("number LIKE ?", "#{prefix}%").pluck(:number).map { |number| number.delete_prefix(prefix).to_i }.max.to_i
    self.number = format("%s%03d", prefix, last + 1)
  end
end
