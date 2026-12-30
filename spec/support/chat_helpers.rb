# La messagerie interne : des comptes nommés et des conversations.
module ChatHelpers
  def chat_user(name, roles: %w[sourcier], **attributes)
    human = Human.create!(name: name, status: "active")
    User.create!(email: "#{name.parameterize}-#{SecureRandom.hex(3)}@example.test", password: "password123", human: human, access_roles: roles, **attributes)
  end

  def chat_channel(by:, name: "Pôle jardin", roles: %w[sourcier], kind: "channel", people: [])
    Chat::SaveChannel.new(user: by).call(name: name, kind: kind, roles: roles, people: people.map(&:id)).tap { |channel| raise channel.errors.full_messages.to_sentence if channel.errors.any? }
  end

  def chat_ping(by, *others) = Chat::OpenPing.call(user: by, people: others.map(&:id))

  def chat_post(conversation, by, html, **options) = Chat::PostMessage.new(conversation: conversation, author: by).call(html: html, **options)

  def at(user) = %(<span data-u="#{user == :all ? 'all' : user.id}">@quelqu’un</span>)

  # Ce que cette personne lit, conversation par conversation.
  def chat_state(user, conversation) = Chat::Payload.new(user).conversations.find { |item| item[:id] == conversation.id }

  def json = JSON.parse(response.body, symbolize_names: true)
end

RSpec.configure { |config| config.include ChatHelpers }
