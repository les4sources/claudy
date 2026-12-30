# Le solde approuvé d'un compte : débit positif, crédit négatif, comme
# `JournalLine#signed_cents`.
# == Schema Information
#
# Table name: approved_balances
#
#  id                    :bigint           not null, primary key
#  balance_cents         :bigint           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  approved_statement_id :bigint           not null
#  general_account_id    :bigint           not null
#
# Indexes
#
#  index_approved_balances_on_general_account_id  (general_account_id)
#  index_approved_balances_one_per_account        (approved_statement_id,general_account_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (approved_statement_id => approved_statements.id)
#  fk_rails_...  (general_account_id => general_accounts.id)
#
class ApprovedBalance < ApplicationRecord
  belongs_to :approved_statement
  belongs_to :general_account

  validates :balance_cents, numericality: { only_integer: true, other_than: 0 }
  validates :general_account_id, uniqueness: { scope: :approved_statement_id }
end
