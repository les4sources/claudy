# Un message mis de côté par une personne, pour elle seule.
# == Schema Information
#
# Table name: chat_saved_messages
#
#  id         :bigint           not null, primary key
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  message_id :bigint           not null
#  user_id    :bigint           not null
#
# Indexes
#
#  index_chat_saved_messages_on_message_id              (message_id)
#  index_chat_saved_messages_on_user_id_and_message_id  (user_id,message_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (message_id => chat_messages.id) ON DELETE => cascade
#  fk_rails_...  (user_id => users.id) ON DELETE => cascade
#
class ChatSavedMessage < ApplicationRecord
  belongs_to :message, class_name: "ChatMessage", inverse_of: :saves
  belongs_to :user
end
