# Ce qu'une conversation est pour une personne : lue jusqu'où, en favori, et
# quand la prévenir. Dans un canal privé ou un ping, c'est aussi ce qui l'y met.
# == Schema Information
#
# Table name: chat_memberships
#
#  id              :bigint           not null, primary key
#  favorite        :boolean          default(FALSE), not null
#  notify          :string           default("all"), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  conversation_id :bigint           not null
#  last_read_id    :bigint           default(0), not null
#  user_id         :bigint           not null
#
# Indexes
#
#  index_chat_memberships_on_conversation_id_and_user_id  (conversation_id,user_id) UNIQUE
#  index_chat_memberships_on_user_id                      (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (conversation_id => chat_conversations.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#
class ChatMembership < ApplicationRecord
  NOTIFY = %w[all mentions none].freeze

  belongs_to :conversation, class_name: "ChatConversation", inverse_of: :memberships
  belongs_to :user

  validates :notify, inclusion: { in: NOTIFY }
end
