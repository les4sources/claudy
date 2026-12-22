# Une déclaration TVA déposée (Michael, 2026-12-22) : les grilles telles
# qu'elles étaient ce jour-là, et les écritures qu'elles comptent. Figée : ce
# qui arrive après (une facture en retard, une contre-passation) va dans la
# déclaration suivante.
#
# `declared_cents` est le solde déposé dans Intervat, signé : positif = dû à
# l'État (grille 71), négatif = dû par l'État (grille 72).
# == Schema Information
#
# Table name: vat_returns
#
#  id                :bigint           not null, primary key
#  declared_cents    :bigint           not null
#  filed_on          :date             not null
#  grids             :jsonb            not null
#  journal_entry_ids :bigint           default([]), not null, is an Array
#  period_end        :date             not null
#  period_start      :date             not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  legal_entity_id   :bigint           not null
#  user_id           :bigint
#
# Indexes
#
#  index_vat_returns_on_legal_entity_id                   (legal_entity_id)
#  index_vat_returns_on_legal_entity_id_and_period_start  (legal_entity_id,period_start) UNIQUE
#  index_vat_returns_on_user_id                           (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (legal_entity_id => legal_entities.id)
#  fk_rails_...  (user_id => users.id)
#
class VatReturn < ApplicationRecord
  has_paper_trail

  belongs_to :legal_entity
  belongs_to :user, optional: true

  validates :period_start, presence: true, uniqueness: { scope: :legal_entity_id, message: "a déjà sa déclaration" }
  validates :period_end, :filed_on, presence: true
  validates :declared_cents, numericality: { only_integer: true }

  scope :chronological, -> { order(:period_start) }

  def quarter = Accounting::Vat::Quarter.covering(period_start)
  def computed = Accounting::Vat::Grids.new(grids)
end
