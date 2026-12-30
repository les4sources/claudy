require "rails_helper"

RSpec.describe "Messagerie : messages", type: :request do
  let(:malau) { chat_user("Malau") }
  let(:olivier) { chat_user("Olivier") }
  let(:bene) { chat_user("Béné") }
  let!(:channel) { [malau, olivier, bene] && chat_channel(by: malau) }

  def page(user, conversation = channel, **params)
    sign_in user
    get "/messagerie/conversations/#{conversation.id}", params: params
    json[:messages]
  end

  it "envoie un message, une seule fois même si l'envoi repart" do
    sign_in olivier
    2.times { post "/messagerie/conversations/#{channel.id}/messages", params: { html: "<p>Bonjour <b>tous</b></p>", key: "abc" }, as: :json }

    expect(response).to have_http_status(:created)
    expect(json).to include(html: "<p>Bonjour <strong>tous</strong></p>", by: olivier.id, key: "abc", convId: channel.id)
    expect(channel.messages.count).to eq(1)
    expect(chat_state(olivier, channel)).to include(unread: 0)
    expect(chat_state(malau, channel)).to include(unread: 1, hot: 0)
  end

  it "refuse un message vide" do
    sign_in olivier
    post "/messagerie/conversations/#{channel.id}/messages", params: { html: "<p><br></p>" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "compte à part ce qui nous mentionne" do
    chat_post(channel, malau, "<p>Un mot #{at(olivier)}</p>")
    chat_post(channel, malau, "<p>#{at(:all)} à table</p>")
    expect(chat_state(olivier, channel)).to include(unread: 2, hot: 2)
    expect(chat_state(bene, channel)).to include(unread: 2, hot: 1)
    ping = chat_ping(malau, bene)
    chat_post(ping, malau, "<p>Salut</p>")
    expect(chat_state(bene, ping)).to include(unread: 1, hot: 1)
  end

  it "se corrige et se supprime par qui l'a écrit, avec « Annuler »" do
    message = chat_post(channel, malau, "<p>Vendredi 16h</p>")
    sign_in olivier
    patch "/messagerie/messages/#{message.id}", params: { html: "<p>Jamais</p>" }, as: :json
    expect(response).to have_http_status(:forbidden)
    delete "/messagerie/messages/#{message.id}", as: :json
    expect(response).to have_http_status(:forbidden)

    sign_in malau
    patch "/messagerie/messages/#{message.id}", params: { html: "<p>Vendredi 17h</p>" }, as: :json
    expect(json).to include(html: "<p>Vendredi 17h</p>", edited: true)
    delete "/messagerie/messages/#{message.id}", as: :json
    expect(json).to include(deleted: true, html: "")
    expect(page(olivier)).to be_empty
    expect(chat_state(olivier, channel)).to include(unread: 0)
    sign_in malau
    patch "/messagerie/messages/#{message.id}/restore", as: :json
    expect(page(olivier).first).to include(html: "<p>Vendredi 17h</p>")
  end

  it "pose et reprend une réaction, un emoji seulement" do
    message = chat_post(channel, malau, "<p>La benne est là</p>")
    sign_in olivier
    post "/messagerie/messages/#{message.id}/react", params: { emoji: "🧑‍🌾" }, as: :json
    expect(json[:reacts]).to eq([{ emoji: "🧑‍🌾", who: [olivier.id] }])
    post "/messagerie/messages/#{message.id}/react", params: { emoji: "🧑‍🌾" }, as: :json
    expect(json[:reacts]).to eq([])
    ["bravo", "<b>", "👍 non", "1"].each do |emoji|
      post "/messagerie/messages/#{message.id}/react", params: { emoji: emoji }, as: :json
      expect(response).to have_http_status(:unprocessable_content), emoji
    end
    %w[❤️ ✅ ☀️ 🫏 ♻️ 🛏️].each do |emoji|
      post "/messagerie/messages/#{message.id}/react", params: { emoji: emoji }, as: :json
      expect(response).to have_http_status(:ok), emoji
    end
  end

  it "met un message de côté, pour soi seul·e" do
    message = chat_post(channel, malau, "<p>Code : 2580A</p>")
    sign_in olivier
    post "/messagerie/messages/#{message.id}/mis-de-cote", as: :json
    get "/messagerie/mis-de-cote", as: :json
    expect(json[:messages].map { |item| item[:id] }).to eq([message.id])
    get "/messagerie/sync", params: { since: 0 }
    expect(json[:savedCount]).to eq(1)
    sign_in malau
    get "/messagerie/mis-de-cote", as: :json
    expect(json[:messages]).to be_empty
    sign_in olivier
    delete "/messagerie/messages/#{message.id}/mis-de-cote", as: :json
    get "/messagerie/mis-de-cote", as: :json
    expect(json[:messages]).to be_empty
  end

  it "redevient à lire à partir d'un message" do
    first = chat_post(channel, malau, "<p>Un</p>")
    chat_post(channel, malau, "<p>Deux</p>")
    sign_in olivier
    patch "/messagerie/conversations/#{channel.id}/read", params: { last_id: ChatMessage.maximum(:id) }, as: :json
    patch "/messagerie/messages/#{first.id}/unread", as: :json
    expect(chat_state(olivier, channel)).to include(unread: 2)
  end

  it "remonte par pages, ou s'ouvre autour d'un message retrouvé" do
    stub_const("Chat::Payload::PAGE", 4)
    ids = Array.new(10) { |index| chat_post(channel, malau, "<p>Message #{index}</p>").id }

    expect(page(olivier).map { |item| item[:id] }).to eq(ids.last(4))
    expect(json[:more]).to be(true)
    expect(page(olivier, before: ids[2]).map { |item| item[:id] }).to eq(ids.first(2))
    expect(json[:more]).to be(false)
    expect(page(olivier, around: ids[4]).map { |item| item[:id] }).to eq(ids[3..])
  end

  describe "les fils" do
    let!(:root) { chat_post(channel, olivier, "<p>Qui est là vendredi ?</p>") }

    def thread_unread(user) = Chat::Payload.new(user).threads_unread

    it "range les réponses hors du canal, et prévient qui l'a ouvert, qui répond et qui est mentionné" do
      chat_post(channel, bene, "<p>Moi, jusqu'à 17h30.</p>", parent: root)
      expect(thread_unread(olivier)).to eq(1)
      expect(thread_unread(malau)).to eq(0)

      reply = chat_post(channel, olivier, "<p>#{at(malau)} tu prends la suite ?</p>", parent: root)
      expect([malau, bene, olivier].map { |user| thread_unread(user) }).to eq([1, 1, 0])

      expect(page(malau).size).to eq(1)
      expect(json[:messages].first).to include(replies: 2, replyPeople: [bene.id, olivier.id], threadUnread: 1, followed: true)
      get "/messagerie/messages/#{root.id}/thread", as: :json
      expect(json[:replies].size).to eq(2)
      patch "/messagerie/messages/#{root.id}/thread/read", params: { last_id: reply.id }, as: :json
      expect(thread_unread(malau)).to eq(0)
      get "/messagerie/fils", as: :json
      expect(json[:threads].first[:root][:id]).to eq(root.id)
      expect(json[:threads].first[:tail].size).to eq(2)
    end

    it "montre aussi une réponse dans la conversation, sans la compter deux fois" do
      reply = chat_post(channel, bene, "<p>Moi !</p>", parent: root, also: true)
      expect(page(olivier).map { |item| item[:id] }).to eq([root.id, reply.id])
      expect(chat_state(olivier, channel)).to include(unread: 1)
      expect(thread_unread(olivier)).to eq(0)
    end

    it "répond toujours au premier message du fil" do
      reply = chat_post(channel, bene, "<p>Moi !</p>", parent: root)
      sign_in malau
      post "/messagerie/conversations/#{channel.id}/messages", params: { html: "<p>Et moi</p>", parent_id: reply.id }, as: :json
      expect(json[:parentId]).to eq(root.id)
    end

    it "garde les réponses des autres quand le premier message est supprimé" do
      chat_post(channel, bene, "<p>Moi !</p>", parent: root)
      sign_in olivier
      delete "/messagerie/messages/#{root.id}", as: :json
      expect(page(malau).first).to include(deleted: true, html: "", replies: 1)
      get "/messagerie/messages/#{root.id}/thread", as: :json
      expect(json[:replies].size).to eq(1)
    end
  end

  describe "se mettre à jour" do
    it "rend ce qui a bougé depuis, et rien des conversations des autres" do
      old = chat_post(channel, malau, "<p>Ancien</p>")
      ChatMessage.update_all(touched_at: 1.hour.ago)
      since = (1.minute.ago.to_f * 1000).to_i
      chat_post(chat_ping(malau, bene), malau, "<p>Entre nous</p>")
      fresh = chat_post(channel, malau, "<p>Nouveau</p>")

      sign_in olivier
      get "/messagerie/sync", params: { since: since }
      expect(json[:messages].map { |item| item[:id] }).to eq([fresh.id])
      expect(json).to include(stale: false)
      expect(json[:cursor]).to be > since

      post "/messagerie/messages/#{old.id}/react", params: { emoji: "👍" }, as: :json
      get "/messagerie/sync", params: { since: since }
      expect(json[:messages].map { |item| item[:id] }).to eq([old.id, fresh.id])
    end

    it "annonce à l'ouverture ce qui est arrivé pendant l'absence, selon les réglages" do
      chat_post(channel, malau, "<p>Un</p>")
      last = chat_post(channel, malau, "<p>Deux</p>")
      sign_in olivier
      get "/messagerie", as: :json
      expect(json[:arrivals].map { |item| item[:id] }).to eq([last.id])
      patch "/messagerie/conversations/#{channel.id}/settings", params: { notify: "mentions" }, as: :json
      get "/messagerie", as: :json
      expect(json[:arrivals]).to be_empty
    end

    it "prévient les écrans de qui peut lire, et d'eux seuls" do
      ping = chat_ping(malau, bene)
      expect { chat_post(ping, malau, "<p>Coucou</p>") }
        .to have_broadcasted_to("chat:#{bene.id}").with(t: "sync")
        .and have_broadcasted_to("chat:#{malau.id}")
        .and have_broadcasted_to("chat:#{olivier.id}").exactly(0).times
    end
  end

  it "cherche sans accents ni casse, dans ce qu'on peut lire" do
    chat_post(channel, malau, "<p>La clé de la buanderie est à l'étagère du haut</p>")
    chat_post(chat_ping(malau, bene), malau, "<p>L'étagère, c'est secret</p>")
    sign_in olivier
    get "/messagerie/recherche", params: { q: "ETAGERE" }
    expect(json[:messages].map { |item| item[:text] }).to eq(["La clé de la buanderie est à l'étagère du haut"])
  end
end
