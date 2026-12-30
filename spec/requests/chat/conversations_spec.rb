require "rails_helper"

RSpec.describe "Messagerie : conversations", type: :request do
  let(:malau) { chat_user("Malau") }
  let(:olivier) { chat_user("Olivier") }
  let(:gaelle) { chat_user("Gaëlle", roles: %w[administratif]) }
  let(:nino) { chat_user("Nino", roles: %w[kid]) }

  before { [malau, olivier, gaelle, nino] }

  def names(user)
    sign_in user
    get "/messagerie", as: :json
    json[:conversations].filter_map { |conversation| conversation[:name] }
  end

  it "ouvre un canal à qui porte l'un de ses rôles, et à personne d'autre" do
    chat_channel(by: malau, name: "Papiers", roles: %w[administratif])

    expect(names(gaelle)).to include("Papiers")
    expect(names(malau)).to include("Papiers"), "qui l'a créé y reste"
    expect(names(olivier)).not_to include("Papiers")
  end

  it "réserve un canal privé aux personnes choisies" do
    channel = chat_channel(by: malau, name: "Surprise", kind: "private", people: [nino])

    expect(names(nino)).to include("Surprise")
    expect(names(olivier)).not_to include("Surprise")

    get "/messagerie/conversations/#{channel.id}", as: :json
    expect(response).to have_http_status(:not_found)
    post "/messagerie/conversations/#{channel.id}/messages", params: { html: "<p>Coucou</p>" }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(ChatMessage.count).to eq(0)
  end

  it "retire l'accès à qui quitte un canal privé" do
    channel = chat_channel(by: malau, name: "Surprise", kind: "private", people: [nino, olivier])
    sign_in malau
    patch "/messagerie/conversations/#{channel.id}", params: { name: "Surprise", kind: "private", people: [olivier.id] }, as: :json

    expect(response).to have_http_status(:ok)
    expect(names(nino)).not_to include("Surprise")
    expect(names(olivier)).to include("Surprise")
  end

  it "n'ouvre pas un canal devenu privé à ceux qui l'avaient par leur rôle" do
    channel = chat_channel(by: malau, name: "Pôle", roles: %w[sourcier])
    expect(names(olivier)).to include("Pôle")

    Chat::SaveChannel.new(user: malau, channel: channel).call(name: "Pôle", kind: "private", people: [gaelle.id])
    expect(names(olivier)).not_to include("Pôle")
    expect(names(gaelle)).to include("Pôle")
  end

  it "crée un canal, les Sourciers d'office côté écran, et refuse un canal sans nom" do
    sign_in olivier
    post "/messagerie/conversations", params: { name: "  Pôle   jardin ", about: "Semis", kind: "channel", roles: %w[sourcier communication] }, as: :json
    expect(response).to have_http_status(:created)
    expect(ChatConversation.find(json[:id])).to have_attributes(name: "Pôle jardin", access_roles: %w[sourcier communication], creator: olivier)

    post "/messagerie/conversations", params: { name: "", kind: "channel", roles: %w[sourcier] }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(json[:error]).to include("manque")
  end

  it "rouvre le ping qui existe déjà avec les mêmes personnes" do
    sign_in olivier
    post "/messagerie/pings", params: { people: [malau.id] }, as: :json
    first = json[:id]
    sign_in malau
    post "/messagerie/pings", params: { people: [olivier.id] }, as: :json
    expect(json[:id]).to eq(first)
    post "/messagerie/pings", params: { people: [olivier.id, nino.id] }, as: :json
    expect(json[:id]).not_to eq(first)
    expect(names(gaelle)).to be_empty
  end

  it "laisse écrire à tout le monde, porteur restreint compris, qui n'a que les canaux des porteurs" do
    hugo = chat_user("Hugo", roles: %w[sourcier], restricted_to_experiences: true)
    chat_channel(by: malau, name: "Sourciers", roles: %w[sourcier])
    chat_channel(by: malau, name: "Porteurs", roles: %w[porteur])

    expect(names(hugo)).to eq(["Porteurs"])
    expect(json[:people].map { |person| person[:name] }).to include("Malau", "Nino")
    post "/messagerie/pings", params: { people: [malau.id] }, as: :json
    expect(response).to have_http_status(:ok)
  end

  it "n'écrit plus à un compte désactivé, mais garde son nom" do
    olivier.human.update!(status: "inactive")
    names(malau)
    expect(json[:people].find { |person| person[:name] == "Olivier" }).to include(active: false)
    post "/messagerie/pings", params: { people: [olivier.id] }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "garde le nom d'un ping dont l'autre personne n'a plus de compte actif" do
    ping = chat_ping(malau, olivier)
    olivier.human.update!(status: "inactive")
    expect(chat_state(malau, ping)[:people]).to match_array([malau.id, olivier.id])
  end

  it "se ferme à un compte sans rôle et à qui n'est pas connecté" do
    sign_in chat_user("Personne", roles: [])
    get "/messagerie", as: :json
    expect(response).to have_http_status(:forbidden)
    sign_out :user
    get "/messagerie", as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it "garde pour soi favori, préférence et lecture" do
    channel = chat_channel(by: malau)
    chat_post(channel, malau, "<p>Un</p>")
    last = chat_post(channel, malau, "<p>Deux</p>")
    expect(chat_state(olivier, channel)).to include(unread: 2, hot: 0, favorite: false, notify: "all")

    sign_in olivier
    patch "/messagerie/conversations/#{channel.id}/settings", params: { favorite: true, notify: "mentions" }, as: :json
    patch "/messagerie/conversations/#{channel.id}/read", params: { last_id: last.id }, as: :json
    expect(chat_state(olivier, channel)).to include(unread: 0, favorite: true, notify: "mentions")
    expect(chat_state(malau, channel)).to include(favorite: false)

    patch "/messagerie/conversations/#{channel.id}/read", params: { last_id: 1 }, as: :json
    expect(chat_state(olivier, channel)).to include(unread: 0), "jamais en arrière"
    patch "/messagerie/conversations/#{channel.id}/settings", params: { notify: "fort" }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "commence « tout lu » dans un canal que son rôle ouvre après coup" do
    channel = chat_channel(by: malau, roles: %w[communication])
    chat_post(channel, malau, "<p>Vieux message</p>")
    olivier.update!(access_roles: %w[communication])
    expect(chat_state(olivier, channel)).to include(unread: 0)
  end
end
