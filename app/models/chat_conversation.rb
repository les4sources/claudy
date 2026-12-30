# Une conversation de la messagerie interne (Michael, 2026-12-30) :
# - `channel` : un canal ouvert à qui porte l'un de ses rôles d'accès
#   (`access_roles`), aujourd'hui ou plus tard, et à qui l'a créé ;
# - `private` : un canal privé, réservé aux personnes choisies ;
# - `ping` : un message direct, à une ou plusieurs personnes.
#
# `ChatMembership` dit qui est dans un canal privé ou un ping. Pour un canal
# ouvert par rôle, la même ligne ne retient que ce qui est à soi (lu, favori,
# prévenir) : elle n'ouvre rien. Tout passe donc par `visible_to` et `people`.
# == Schema Information
#
# Table name: chat_conversations
#
#  id           :bigint           not null, primary key
#  about        :string
#  access_roles :string           default([]), not null, is an Array
#  kind         :string           not null
#  name         :string
#  ping_key     :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  creator_id   :bigint
#
# Indexes
#
#  index_chat_conversations_on_creator_id  (creator_id)
#  index_chat_conversations_on_ping_key    (ping_key) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (creator_id => users.id) ON DELETE => nullify
#
class ChatConversation < ApplicationRecord
  KINDS = %w[channel private ping].freeze

  belongs_to :creator, class_name: "User", optional: true
  has_many :memberships, class_name: "ChatMembership", foreign_key: :conversation_id, inverse_of: :conversation, dependent: :delete_all
  has_many :messages, class_name: "ChatMessage", foreign_key: :conversation_id, inverse_of: :conversation, dependent: :destroy

  normalizes :name, :about, with: ->(value) { value.to_s.squish.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :name, presence: { message: "manque" }, length: { maximum: 60, message: "est trop long (60 caractères au plus)" }, unless: :ping?
  validates :about, length: { maximum: 140, message: "est trop long (140 caractères au plus)" }
  validate :roles_are_known, if: :channel?

  # Un compte restreint à ses activités est porteur·euse et rien d'autre ici
  # aussi : c'est la règle du Guide (`User#guide_roles`).
  scope :visible_to, lambda { |user|
    where(<<~SQL.squish, roles: user.guide_roles.presence || [""], user_id: user.id)
      (chat_conversations.kind = 'channel' AND (chat_conversations.access_roles && ARRAY[:roles]::varchar[] OR chat_conversations.creator_id = :user_id))
      OR (chat_conversations.kind <> 'channel' AND EXISTS (
        SELECT 1 FROM chat_memberships m WHERE m.conversation_id = chat_conversations.id AND m.user_id = :user_id))
    SQL
  }

  KINDS.each { |name| define_method(:"#{name}?") { kind == name } }

  def self.ping_key_for(user_ids) = user_ids.map(&:to_i).uniq.sort.join("-")

  private

  def roles_are_known
    errors.add(:access_roles, "manquent : choisis au moins un rôle") if access_roles.blank?
    errors.add(:access_roles, "inconnus") if (access_roles - Access::ROLE_NAMES).any?
  end
end
