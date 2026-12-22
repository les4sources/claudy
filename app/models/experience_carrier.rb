# Une personne qui porte une activité (Michael, 2026-12-22 : « il faut que
# plusieurs personnes puissent porter une activité »). Ne pas écrire ici
# directement : `Experience#carrier_human_ids=` tient `human_id` à jour avec.
# == Schema Information
#
# Table name: experience_carriers
#
#  id            :bigint           not null, primary key
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  experience_id :bigint           not null
#  human_id      :bigint           not null
#
# Indexes
#
#  index_experience_carriers_on_experience_id_and_human_id  (experience_id,human_id) UNIQUE
#  index_experience_carriers_on_human_id                    (human_id)
#
# Foreign Keys
#
#  fk_rails_...  (experience_id => experiences.id)
#  fk_rails_...  (human_id => humans.id)
#
class ExperienceCarrier < ApplicationRecord
  belongs_to :experience
  belongs_to :human

  # Les porteurs d'une activité disent qui peut être payé : on garde la trace.
  has_paper_trail

  validates :human_id, uniqueness: { scope: :experience_id }
end
