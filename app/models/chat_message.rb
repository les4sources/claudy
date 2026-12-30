# Un message. Une réponse dans un fil porte son `parent` (toujours le premier
# message du fil) ; `also_in_channel` la montre aussi dans la conversation.
#
# `body_html` est assaini à l'écriture (`Chat::Html`) ; `body_text` sert à la
# recherche et aux extraits. Supprimer laisse la ligne (`deleted_at`) : on peut
# annuler, et un fil ne perd pas les réponses des autres.
# == Schema Information
#
# Table name: chat_messages
#
#  id              :bigint           not null, primary key
#  also_in_channel :boolean          default(FALSE), not null
#  body_html       :text             default(""), not null
#  body_text       :text             default(""), not null
#  client_key      :string
#  deleted_at      :datetime
#  edited_at       :datetime
#  mentions        :bigint           default([]), not null, is an Array
#  mentions_all    :boolean          default(FALSE), not null
#  touched_at      :datetime         not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  author_id       :bigint
#  conversation_id :bigint           not null
#  parent_id       :bigint
#
# Indexes
#
#  index_chat_messages_on_author_id                 (author_id)
#  index_chat_messages_on_author_id_and_client_key  (author_id,client_key) UNIQUE WHERE (client_key IS NOT NULL)
#  index_chat_messages_on_conversation_id_and_id    (conversation_id,id)
#  index_chat_messages_on_parent_id_and_id          (parent_id,id)
#  index_chat_messages_on_touched_at                (touched_at)
#
# Foreign Keys
#
#  fk_rails_...  (author_id => users.id) ON DELETE => nullify
#  fk_rails_...  (conversation_id => chat_conversations.id) ON DELETE => cascade
#  fk_rails_...  (parent_id => chat_messages.id) ON DELETE => cascade
#
class ChatMessage < ApplicationRecord
  belongs_to :conversation, class_name: "ChatConversation", inverse_of: :messages
  belongs_to :author, class_name: "User", optional: true
  belongs_to :parent, class_name: "ChatMessage", optional: true, inverse_of: :replies
  has_many :replies, class_name: "ChatMessage", foreign_key: :parent_id, inverse_of: :parent, dependent: :destroy
  has_many :files, -> { order(:position, :id) }, class_name: "ChatFile", foreign_key: :message_id, inverse_of: :message, dependent: :destroy
  has_many :reactions, -> { order(:id) }, class_name: "ChatReaction", foreign_key: :message_id, inverse_of: :message, dependent: :delete_all
  has_many :saves, class_name: "ChatSavedMessage", foreign_key: :message_id, inverse_of: :message, dependent: :delete_all
  has_many :follows, class_name: "ChatThreadFollow", foreign_key: :message_id, inverse_of: :message, dependent: :delete_all

  scope :kept, -> { where(deleted_at: nil) }
  # Ce qui se lit dans la conversation même, par opposition à ses fils.
  scope :in_channel, -> { where("chat_messages.parent_id IS NULL OR chat_messages.also_in_channel") }
  scope :visible_to, ->(user) { where(conversation_id: ChatConversation.visible_to(user).select(:id)) }

  before_validation { self.touched_at ||= Time.current }

  def root = parent || self

  def deleted? = deleted_at.present?

  def for?(user) = mentions_all || mentions.include?(user.id)

  # À redemander par les écrans ouverts, et son fil avec lui.
  def touched!
    ChatMessage.where(id: [id, parent_id].compact).update_all(touched_at: Time.current)
  end
end
