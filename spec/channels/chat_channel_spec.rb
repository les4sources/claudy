require "rails_helper"

RSpec.describe ChatChannel, type: :channel do
  let(:malau) { chat_user("Malau") }
  let(:olivier) { chat_user("Olivier") }
  let(:bene) { chat_user("Béné") }

  before { stub_connection current_user: malau }

  it "écoute son propre fil" do
    subscribe
    expect(subscription).to have_stream_from("chat:#{malau.id}")
  end

  it "dit qui écrit, aux autres de la conversation seulement" do
    ping = [bene] && chat_ping(malau, olivier)
    subscribe
    expect { perform :typing, conversation: ping.id }
      .to have_broadcasted_to("chat:#{olivier.id}").with(t: "typing", conversation: ping.id, thread: nil, by: malau.id)
      .and have_broadcasted_to("chat:#{malau.id}").exactly(0).times
  end

  it "se tait pour une conversation qu'on ne lit pas" do
    ping = chat_ping(olivier, bene)
    subscribe
    expect { perform :typing, conversation: ping.id }.to have_broadcasted_to("chat:#{olivier.id}").exactly(0).times
  end
end

RSpec.describe ApplicationCable::Connection, type: :channel do
  def warden(user) = { "warden" => instance_double(Warden::Proxy, user: user) }

  it "s'ouvre avec la session, et se refuse sans" do
    user = chat_user("Malau")
    connect "/cable", env: warden(user)
    expect(connection.current_user).to eq(user)
    expect { connect "/cable", env: warden(nil) }.to have_rejected_connection
    expect { connect "/cable", env: warden(chat_user("Personne", roles: [])) }.to have_rejected_connection
  end
end
