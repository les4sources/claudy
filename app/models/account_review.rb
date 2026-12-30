# Un compte du plan comptable relu et jugé bon pour un exercice : le « tout est
# bon » de la revue de l'année (`Accounting::YearReview`). Ne touche à aucune
# écriture.
# == Schema Information
#
# Table name: account_reviews
#
#  id                 :bigint           not null, primary key
#  line_ids           :bigint           default([]), not null, is an Array
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  fiscal_year_id     :bigint           not null
#  general_account_id :bigint           not null
#  user_id            :bigint
#
# Indexes
#
#  index_account_reviews_on_fiscal_year_id_and_general_account_id  (fiscal_year_id,general_account_id) UNIQUE
#  index_account_reviews_on_general_account_id                     (general_account_id)
#  index_account_reviews_on_user_id                                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (fiscal_year_id => fiscal_years.id)
#  fk_rails_...  (general_account_id => general_accounts.id)
#  fk_rails_...  (user_id => users.id)
#
class AccountReview < ApplicationRecord
  belongs_to :fiscal_year
  belongs_to :general_account
  belongs_to :user, optional: true

  validates :general_account_id, uniqueness: { scope: :fiscal_year_id }
end
