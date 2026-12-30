require "rails_helper"

# La page web d'un événement et ses visiteurs, lus dans Plausible.
RSpec.describe "Événements — page web et visites", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "editrice@les4sources.be", password: "password123") }
  let!(:category) { EventCategory.create!(name: "Parties", color: "amber") }
  let!(:event) do
    Event.create!(name: "Pizza party", event_category: category, location: "La grange", web_page_url: "/evenements/pizza-party",
                  starts_at: Time.zone.parse("2026-09-18 18:30"), ends_at: Time.zone.parse("2026-09-18 22:00"))
  end
  let!(:unannounced) do
    Event.create!(name: "Réunion", event_category: category,
                  starts_at: Time.zone.parse("2026-10-01 18:00"), ends_at: Time.zone.parse("2026-10-01 22:00"))
  end

  # Aucune clé, quel que soit l'environnement qui lance les tests.
  around do |example|
    previous = ENV.delete("PLAUSIBLE_API_KEY")
    example.run
    ENV["PLAUSIBLE_API_KEY"] = previous
  end

  before { sign_in user }

  # Les visites viennent dans une seconde requête, comme le fait la page.
  def deferred(path, component)
    get path, headers: { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s,
                         "X-Inertia-Partial-Component" => component, "X-Inertia-Partial-Data" => "visits" }
    JSON.parse(response.body).dig("props", "visits")
  end

  it "filtre la liste selon la page web, sans attendre Plausible" do
    get events_path
    expect(inertia.props[:events].pluck("webPageUrl")).to eq([nil, "https://www.les4sources.be/evenements/pizza-party"])
    expect(inertia.props).not_to have_key(:visits)

    get events_path(state: "page")
    expect(inertia.props[:events].pluck("name")).to eq(["Pizza party"])

    get events_path(state: "sans-page")
    expect(inertia.props[:events].pluck("name")).to eq(["Réunion"])
  end

  it "apporte les visiteurs de la liste et de la fiche" do
    allow_any_instance_of(Plausible::PageVisits).to receive(:totals).with(["/evenements/pizza-party"]).and_return("/evenements/pizza-party" => 42)
    expect(deferred(events_path, "events/index")).to eq("data" => [{ "id" => event.id, "visitors" => 42 }], "error" => nil)

    detail = { visitors: 42, pageviews: 60, recent: 7, sources: [] }
    allow_any_instance_of(Plausible::PageVisits).to receive(:detail).with("/evenements/pizza-party").and_return(detail)
    expect(deferred(event_path(event), "events/show")["data"]).to include("visitors" => 42, "recent" => 7)
  end

  it "dit que Plausible n'est pas branché plutôt que d'échouer" do
    expect(deferred(event_path(event), "events/show")).to match("data" => nil, "error" => /pas encore branché/)
  end

  it "montre l'adresse sur la fiche, ou son absence" do
    get event_path(event)
    expect(inertia.props[:info]).to include("location" => "La grange", "webPage" => include("url" => "https://www.les4sources.be/evenements/pizza-party"))

    get event_path(unannounced)
    expect(inertia.props[:info]["webPage"]).to be_nil
  end

  it "enregistre l'adresse et refuse une page d'ailleurs" do
    dates = { starts_at_date: "2026-10-01", ends_at_date: "2026-10-01" }
    patch event_path(unannounced), params: { event: dates.merge(web_page_url: "https://les4sources.be/evenements/reunion/") }
    expect(unannounced.reload.web_page_url).to eq("https://www.les4sources.be/evenements/reunion")

    patch event_path(unannounced), params: { event: dates.merge(web_page_url: "https://example.org/x") }
    expect(unannounced.reload.web_page_url).to eq("https://www.les4sources.be/evenements/reunion")
  end

  it "duplique sans les dates ni la page web" do
    team = Team.create!(name: "Accueil")
    anna = Human.create!(name: "Anna")
    event.update!(team: team, organizer_share_percent: 60, notes: "<div>Penser au bois</div>")
    event.event_organizers.create!(human: anna, weight: 2)

    get duplicate_event_path(event)

    expect_inertia.to render_component("events/new")
    expect(inertia.props[:source]).to eq("id" => event.id, "name" => "Pizza party")
    expect(inertia.props[:event]).to include("name" => "Pizza party", "location" => "La grange", "startsAtDate" => "", "webPageUrl" => "")
    expect(Event.count).to eq(2)
  end
end
