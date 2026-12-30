# Un emoji posé par une personne sur un message.
# == Schema Information
#
# Table name: chat_reactions
#
#  id         :bigint           not null, primary key
#  emoji      :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  message_id :bigint           not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_chat_reactions_on_message_id_and_user_id_and_emoji  (message_id,user_id,emoji) UNIQUE
#  index_chat_reactions_on_user_id                           (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (message_id => chat_messages.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#
class ChatReaction < ApplicationRecord
  belongs_to :message, class_name: "ChatMessage", inverse_of: :reactions
  belongs_to :user

  # Un emoji, et rien d'autre : au moins un pictogramme, aucun texte.
  validates :emoji, length: { maximum: 16 }, format: { with: /\A(?=.*(\p{Extended_Pictographic}|\p{Regional_Indicator}|\u20E3))[^\p{L}<>&"'\s]+\z/ }
end
