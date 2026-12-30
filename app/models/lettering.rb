# Un lettrage (Michael, 2026-12-22) : des lignes d'un compte de tiers (40 / 44)
# du même tiers, dont le total fait zéro — la facture et ce qui la paie. Le code
# (« A », « B »… « AA ») suit l'ordre des lettrages de la structure sur le
# compte, comme dans Winbooks.
#
# Les virements internes (58) se pointent aussi, sans tiers et sans devoir faire
# zéro : ce qui manque reste ouvert (`Accounting::InternalTransfers`).
#
# Le lettrage ne change aucun solde : il dit seulement ce qui est soldé. Il se
# défait (`Accounting::Unletter`) sans toucher aux écritures.
# == Schema Information
#
# Table name: letterings
#
#  id                 :bigint           not null, primary key
#  code               :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  general_account_id :bigint           not null
#  legal_entity_id    :bigint           not null
#  third_party_id     :bigint
#  user_id            :bigint
#
# Indexes
#
#  idx_on_legal_entity_id_general_account_id_code_99f635310b  (legal_entity_id,general_account_id,code) UNIQUE
#  index_letterings_on_general_account_id                     (general_account_id)
#  index_letterings_on_legal_entity_id                        (legal_entity_id)
#  index_letterings_on_third_party_id                         (third_party_id)
#  index_letterings_on_user_id                                (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (general_account_id => general_accounts.id)
#  fk_rails_...  (legal_entity_id => legal_entities.id)
#  fk_rails_...  (third_party_id => third_parties.id)
#  fk_rails_...  (user_id => users.id)
#
class Lettering < ApplicationRecord
  has_paper_trail

  belongs_to :legal_entity
  belongs_to :general_account
  belongs_to :third_party, optional: true
  belongs_to :user, optional: true
  has_many :journal_lines, dependent: :nullify

  validates :third_party, presence: true, unless: :transfers?
  validates :code, presence: true, uniqueness: { scope: %i[legal_entity_id general_account_id] }

  def transfers? = general_account&.code.to_s.start_with?(Accounting::InternalTransfers::PREFIX)

  # 1 → « A », 26 → « Z », 27 → « AA ».
  def self.code_for(number)
    code = +""
    while number.positive?
      number -= 1
      code.prepend(("A".ord + (number % 26)).chr)
      number /= 26
    end
    code
  end

  def self.next_code(legal_entity:, general_account:)
    taken = where(legal_entity: legal_entity, general_account: general_account).pluck(:code).to_set
    number = taken.size + 1
    number += 1 while taken.include?(code_for(number))
    code_for(number)
  end
end
