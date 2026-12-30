# Un fil suivi : on l'a ouvert, on y a répondu, ou l'on y est mentionné. Les
# réponses arrivées après `last_read_id` sont à lire dans « Fils ».
# == Schema Information
#
# Table name: chat_thread_follows
#
#  id           :bigint           not null, primary key
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  last_read_id :bigint           default(0), not null
#  message_id   :bigint           not null
#  user_id      :bigint           not null
#
# Indexes
#
#  index_chat_thread_follows_on_message_id              (message_id)
#  index_chat_thread_follows_on_user_id_and_message_id  (user_id,message_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (message_id => chat_messages.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#
class ChatThreadFollow < ApplicationRecord
  belongs_to :message, class_name: "ChatMessage", inverse_of: :follows
  belongs_to :user
end
