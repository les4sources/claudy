require "rails_helper"

# Le registre des décisions, en React (2026-12-26).
RSpec.describe "Registre des décisions", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:human) { Human.create!(name: "Camille Renard", status: "active") }
  let(:user) { User.create!(email: "registre@les4sources.be", password: "password123", human: human) }
  let(:conseil) { GatheringCategory.create!(name: "Conseil", color: "emerald") }
  let(:gathering) do
    Gathering.create!(gathering_category: conseil, starts_at: Time.zone.parse("2026-12-10 09:00"), ends_at: Time.zone.parse("2026-12-10 12:00"))
  end

  before { sign_in user }

  def decide(title, taken_at: Date.new(2026, 12, 10), **attributes)
    Decision.create!(title: title, summary: "En bref", taken_at: taken_at, recorded_by: human, **attributes)
  end

  it "liste les décisions, la dernière prise d'abord" do
    decide("Un souper par mois", taken_at: Date.new(2026, 11, 26))
    decide("Remplacer la chaudière", gathering: gathering, body: "<p>Trois devis comparés.</p>")

    get organisation_decisions_path

    expect_inertia.to render_component("decisions/index")
    expect(inertia.props[:decisions].map { |decision| decision["title"] }).to eq(["Remplacer la chaudière", "Un souper par mois"])
    expect(inertia.props[:decisions].first).to include(
      "takenAt" => "10 décembre 2026", "excerpt" => "Trois devis comparés.",
      "gathering" => { "name" => "Conseil du 10 décembre 2026", "url" => gathering_path(gathering) }
    )
  end

  it "cherche dans le titre, le résumé et le détail, sans casse ni accents" do
    decide("Remplacer la chaudière")
    decide("Autre chose", body: "<p>On garde la CHAUDIÈRE</p>")
    decide("Sans rapport")

    get organisation_decisions_path(q: "chaudiere")

    expect(inertia.props[:decisions].map { |decision| decision["title"] }).to contain_exactly("Remplacer la chaudière", "Autre chose")
  end

  it "ouvre une décision avec son détail et sa discussion" do
    decision = decide("Remplacer la chaudière", body: "<p><strong>Trois</strong> devis</p>")

    get decision_path(decision)

    expect_inertia.to render_component("decisions/show")
    expect(inertia.props[:decision]).to include("bodyHtml" => a_string_including("<strong>Trois</strong>"), "gathering" => nil)
    expect(inertia.props[:thread]).to include("commentableType" => "Decision", "commentableId" => decision.id)
  end

  it "part du rassemblement et du point d'où vient la décision" do
    point = gathering.agenda_items.create!(title: "Chauffage", author: human)

    get new_decision_path(gathering_id: gathering.id, agenda_item_id: point.id)

    expect(inertia.props[:decision]).to include("takenAt" => "2026-12-10", "gatheringId" => gathering.id.to_s, "agendaItemId" => point.id.to_s)
    expect(inertia.props[:gatherings].map { |choice| choice["value"] }).to include(gathering.id.to_s)
    expect(inertia.props[:agendaItems]).to eq([{ "value" => point.id.to_s, "label" => "Chauffage" }])
  end

  describe "consigner" do
    let(:attributes) { { title: "Dix poules", summary: "Pas plus.", taken_at: "2026-12-10", gathering_id: gathering.id } }

    it "mène à la fiche depuis le formulaire complet" do
      post decisions_path, params: { full_form: true, decision: attributes }

      expect(response).to redirect_to(decision_path(Decision.last))
      expect(Decision.last).to have_attributes(recorded_by: human, gathering: gathering)
    end

    it "reste sur le rassemblement depuis sa page" do
      post decisions_path, params: { decision: attributes }

      expect(response).to redirect_to(gathering_path(gathering))
    end

    it "rend le refus sous son champ, le rassemblement gardé" do
      post decisions_path, params: { full_form: true, decision: attributes.merge(title: "") }

      expect(response).to redirect_to(new_decision_path(gathering_id: gathering.id))
      follow_redirect!
      expect(inertia.props[:errors]).to include("title")
    end
  end

  it "se corrige et se retire du registre" do
    decision = decide("Dix poule")

    patch decision_path(decision), params: { decision: { title: "Dix poules" } }
    expect(response).to redirect_to(decision_path(decision))
    expect(decision.reload.title).to eq("Dix poules")

    delete decision_path(decision)
    expect(response).to redirect_to(organisation_decisions_path)
    expect(Decision.count).to eq(0)
  end
end
