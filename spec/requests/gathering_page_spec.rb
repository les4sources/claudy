require "rails_helper"

# La page d'un rassemblement est un écran React (Michael 2026-12-17) : les
# données viennent de `Gatherings::PageProps`, et chaque geste de la page
# (Inertia) revient sur la page au lieu d'ouvrir l'écran Slim du geste.
RSpec.describe "Page d'un rassemblement (React)", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:human) { Human.create!(name: "Malau Hulet", email: "malau@les4sources.be") }
  let(:user) { User.create!(email: "rassemblement@les4sources.be", password: "password123", human_id: human.id) }
  let(:categorie) { GatheringCategory.create!(name: "Popup Day", color: "emerald") }
  let(:gathering) do
    Gathering.create!(gathering_category: categorie, name: "Popup Day",
                      starts_at: Time.zone.parse("2026-12-17 09:00"),
                      ends_at: Time.zone.parse("2026-12-17 12:00"))
  end
  let(:inertia_headers) { { "X-Inertia" => "true", "Accept" => "text/html, application/xhtml+xml" } }

  before do
    travel_to Time.zone.parse("2026-12-17 10:00")
    sign_in user
  end

  def point(title, list: "informations", **attrs)
    gathering.agenda_items.create!(title: title, list: list, author: human, **attrs)
  end

  it "rend la page React avec la phrase, le statut et l'ordre du jour par temps" do
    point("Tour de météo", carrier: human)
    point("Budget 2027", list: "decisions", completed: true)
    suivant = Gathering.create!(gathering_category: categorie, name: "Popup Day",
                                starts_at: Time.zone.parse("2027-01-14 09:00"),
                                ends_at: Time.zone.parse("2027-01-14 12:00"))

    get gathering_path(gathering)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("gatherings/show")
    expect(inertia.props[:gathering]).to include("title" => "Popup Day", "when" => "Ce jeudi de 9h à 12h",
                                                 "status" => { "kind" => "pre", "label" => "En cours" })
    lists = inertia.props[:lists]
    expect(lists.map { |l| l["key"] }).to eq(AgendaItem.lists.keys)
    infos = lists.find { |l| l["key"] == "informations" }
    expect(infos["hint"]).to eq("On partage, on ne débat pas")
    expect(infos["items"].first).to include("title" => "Tour de météo", "done" => false)
    expect(infos["items"].first["carrier"]).to include("name" => "Malau Hulet", "initials" => "MH")
    expect(lists.find { |l| l["key"] == "decisions" }["items"].first["done"]).to be(true)
    expect(inertia.props[:futureGatherings].map { |g| g["id"] }).to eq([suivant.id])
    expect(inertia.props[:gathering]["nextOfCategory"]["url"]).to eq(gathering_path(suivant))
    # La bande du temps du mode réunion lit le début et la fin.
    expect(Time.zone.parse(inertia.props[:gathering]["startsAt"])).to eq(gathering.starts_at)
    expect(Time.zone.parse(inertia.props[:gathering]["endsAt"])).to eq(gathering.ends_at)
  end

  it "ne propose pour les actions que les personnes qui peuvent en recevoir" do
    Human.create!(name: "Eline", actions_enabled: false)

    get gathering_path(gathering)

    expect(inertia.props[:people].map { |p| p["name"] }).to include("Eline", "Malau Hulet")
    expect(inertia.props[:actionPeople].map { |p| p["name"] }).to eq(["Malau Hulet"])
  end

  it "passe les pièces jointes d'un point, avec un lien vers chaque fichier" do
    item = point("Plan du potager")
    item.attachments.attach(io: StringIO.new("%PDF-1.4"), filename: "plan.pdf", content_type: "application/pdf")

    get gathering_path(gathering)

    files = inertia.props[:lists].flat_map { |l| l["items"] }.find { |i| i["id"] == item.id }["attachments"]
    expect(files.size).to eq(1)
    expect(files.first).to include("name" => "plan.pdf")
    expect(files.first["url"]).to eq(rails_blob_path(item.attachments.first))
  end

  it "dit « À venir » avant et « Terminé » après" do
    travel_to Time.zone.parse("2026-12-16 18:00")
    get gathering_path(gathering)
    expect(inertia.props[:gathering]).to include("when" => "Demain de 9h à 12h",
                                                 "status" => { "kind" => "wait", "label" => "À venir" })

    travel_to Time.zone.parse("2026-12-18 08:00")
    get gathering_path(gathering)
    expect(inertia.props[:gathering]["status"]).to eq("kind" => "ok", "label" => "Terminé")
  end

  describe "les gestes de la page reviennent sur la page" do
    it "réordonne les points d'un temps" do
      a = point("A")
      b = point("B")

      patch reorder_gathering_agenda_items_path(gathering), params: { list: "informations", ids: [b.id, a.id] },
                                                            headers: inertia_headers

      expect(response).to redirect_to(gathering_path(gathering))
      expect(gathering.agenda_items.ordered.where(list: "informations").map(&:title)).to eq(%w[B A])
    end

    it "consigne une décision depuis un point et reste sur le rassemblement" do
      item = point("Budget 2027", list: "decisions")

      expect do
        post decisions_path, params: { decision: { title: "On garde le budget", summary: "Vote à l’unanimité", gathering_id: gathering.id,
                                                   agenda_item_id: item.id } },
                             headers: inertia_headers
      end.to change(Decision, :count).by(1)

      expect(response).to redirect_to(gathering_path(gathering))
      get gathering_path(gathering)
      expect(inertia.props[:decisions].first).to include("title" => "On garde le budget",
                                                         "agendaItemId" => item.id)
    end

    it "mène à la fiche de la décision depuis le formulaire complet" do
      post decisions_path, params: { full_form: true, decision: { title: "Ailleurs", summary: "Résumé", gathering_id: gathering.id } }

      expect(response).to redirect_to(decision_path(Decision.last))
    end

    it "ramène une décision refusée sur le rassemblement, avec l'erreur" do
      post decisions_path, params: { decision: { title: "", gathering_id: gathering.id } }, headers: inertia_headers

      expect(response).to redirect_to(gathering_path(gathering))
      expect(flash[:alert]).to be_present
    end
  end
end
