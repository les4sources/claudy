# Les comptes APPROUVÉS d'un exercice : le solde de chaque compte tel que le
# conseil l'a arrêté, quand le grand livre de Claudy ne le redonne pas (les
# années reprises de Winbooks, Michael, 2026-12-30). Rien ici n'est une
# écriture : aucun solde du grand livre n'en dépend. Seuls les comptes annuels
# les lisent (`Accounting::AnnualAccounts`), avec l'écart (`ApprovedGap`).
#
# Un nouvel enregistrement remplace l'ancien, qui reste en base (supprimé en
# douceur) : `Accounting::RecordApprovedStatement`.
# == Schema Information
#
# Table name: approved_statements
#
#  id             :bigint           not null, primary key
#  approved_on    :date
#  deleted_at     :datetime
#  note           :text
#  source         :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  fiscal_year_id :bigint           not null
#
# Indexes
#
#  index_approved_statements_one_per_year  (fiscal_year_id) UNIQUE WHERE (deleted_at IS NULL)
#
# Foreign Keys
#
#  fk_rails_...  (fiscal_year_id => fiscal_years.id)
#
class ApprovedStatement < ApplicationRecord
  has_paper_trail
  has_soft_deletion default_scope: true

  belongs_to :fiscal_year
  has_many :approved_balances, dependent: :destroy

  validates :source, presence: true

  # { compte => centimes }, débit positif, comme `Accounting::Balances`.
  def sums = @sums ||= approved_balances.to_h { |balance| [balance.general_account_id, balance.balance_cents] }

  # Le bilan n'a parfois pas été retrouvé : il ne reste que les charges et
  # produits. Un bilan absent se dit, il ne vaut pas zéro.
  def balance_sheet?
    return @balance_sheet if defined?(@balance_sheet)

    @balance_sheet = GeneralAccount.with_deleted { GeneralAccount.where(id: sums.keys, klass: 1..5).exists? }
  end
end
