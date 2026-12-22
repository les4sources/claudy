# Le régime TVA donné à la main à une pièce (Michael, 2026-12-22), quand le
# grand livre ne suffit pas : une vente sans TVA (à l'étranger ? cocontractant ?
# exemptée ?), un achat à un fournisseur étranger. Une pièce sans ligne ici suit
# la règle automatique de `Accounting::Vat::Reader`.
# == Schema Information
#
# Table name: vat_treatments
#
#  id               :bigint           not null, primary key
#  treatment        :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  journal_entry_id :bigint           not null
#  user_id          :bigint
#
# Indexes
#
#  index_vat_treatments_on_journal_entry_id  (journal_entry_id) UNIQUE
#  index_vat_treatments_on_user_id           (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (journal_entry_id => journal_entries.id)
#  fk_rails_...  (user_id => users.id)
#
class VatTreatment < ApplicationRecord
  SALES = {
    "rate_21" => "Taxée à 21 %",
    "rate_12" => "Taxée à 12 %",
    "rate_6" => "Taxée à 6 %",
    "reverse_charge" => "Belgique, TVA due par le client (cocontractant)",
    "eu_services" => "Service à un assujetti de l'Union européenne",
    "eu_goods" => "Livraison de biens dans l'Union européenne",
    "exempt" => "Exemptée avec droit à déduction, ou hors Europe",
    "exempt_no_deduction" => "Exemptée sans droit à déduction",
    "out" => "Hors déclaration"
  }.freeze

  PURCHASES = {
    "standard" => "Achat belge ordinaire",
    "reverse_charge" => "Belgique, TVA due par nous (cocontractant)",
    "eu_services" => "Service d'un fournisseur de l'Union européenne",
    "eu_goods" => "Biens achetés dans l'Union européenne",
    "foreign_services" => "Fournisseur hors Europe, TVA due par nous",
    "import" => "Importation avec report de perception",
    "out" => "Hors déclaration"
  }.freeze

  has_paper_trail

  belongs_to :journal_entry
  belongs_to :user, optional: true

  validates :treatment, inclusion: { in: (SALES.keys + PURCHASES.keys).uniq }
end
