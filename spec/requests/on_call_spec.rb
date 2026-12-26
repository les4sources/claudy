require "rails_helper"
require Rails.root.join("spec/support/env_helpers")

# Ligne de garde — écran admin.
RSpec.describe "Ligne de garde (admin)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "garde@les4sources.be", password: "password123") }
  let!(:role) { Role.find_or_create_by!(id: OnCall::Resolver::WATCHMAN_ROLE_ID) { |r| r.name = "Veilleur·euse" } }
  let(:ana) { Human.create!(name: "Ana", phone: "0470 11 11 11") }
  let(:bob) { Human.create!(name: "Bob", phone: "0470 22 22 22") }
  let(:today) { OnCall::Resolver.new.duty_date }

  before { sign_in user }

  it "montre qui décroche maintenant et les derniers appels" do
    HumanRole.create!(human: ana, role: role, date: today, status: :selected)
    PhoneCall.create!(call_sid: "CA1", from_number: "+32478000000", on_call_human: ana,
                      outcome: "answered_on_call",
                      attempts: [{ "step" => "on_call", "human_id" => ana.id, "number" => ana.phone,
                                   "status" => "completed", "duration" => 42 }])

    get on_call_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("on_call/show")
    expect(inertia.props[:now]["onCall"]).to include("phone" => "+32 470 11 11 11", "person" => include("name" => "Ana"))
    expect(inertia.props[:days].first["watchers"]).to contain_exactly(include("ringing" => true, "reachable" => true))
    expect(inertia.props[:calls]).to contain_exactly(
      include("from" => "+32 478 00 00 00", "outcomeLabel" => "Répondu par le veilleur", "attempts" => ["Veilleur (Ana) : completed · 42 s"])
    )
  end

  it "reste lisible sans veilleur ni appel" do
    get on_call_path

    expect(inertia.props[:now]).to include("onCall" => nil, "backup" => nil)
    expect(inertia.props[:days].size).to eq(14)
    expect(inertia.props[:calls]).to eq([])
  end

  it "désigne le veilleur qui tient le téléphone" do
    HumanRole.create!(human: ana, role: role, date: today, status: :selected)
    bob_role = HumanRole.create!(human: bob, role: role, date: today, status: :selected)

    patch phone_holder_on_call_path(human_role_id: bob_role.id)

    expect(response).to redirect_to(on_call_path)
    expect(OnCall::Resolver.new(duty_date: today).on_call).to eq(bob)
  end

  it "enregistre l'heure de bascule et refuse une heure hors bornes" do
    patch on_call_path, params: { handover_hour: "8" }
    expect(OnCall::Config.handover_hour).to eq(8)

    patch on_call_path, params: { handover_hour: "25" }
    expect(flash[:alert]).to be_present
    expect(OnCall::Config.handover_hour).to eq(8)
  end
end
