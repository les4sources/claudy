require "rails_helper"

# Admin des événements : publication sur le site et duplication.
RSpec.describe "Événements — publication et duplication", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "editrice@les4sources.be", password: "password123") }
  let!(:category) { EventCategory.create!(name: "Parties", color: "amber") }
  let!(:event) do
    Event.create!(name: "Pizza party", event_category: category,
                  starts_at: Time.zone.parse("2026-09-18 18:30"), ends_at: Time.zone.parse("2026-09-18 22:00"),
                  summary: "Le four est chaud.", location: "La grange")
  end

  before { sign_in user }

  it "publie puis dépublie depuis la fiche, en gardant le slug" do
    post publish_event_path(event)
    expect(response).to redirect_to(event_path(event))
    expect(event.reload).to be_published
    expect(event.slug).to eq("pizza-party-septembre-2026")

    get event_path(event)
    expect(inertia.props[:info]["site"]).to include("url" => "https://www.les4sources.be/evenements/pizza-party-septembre-2026",
                                                    "publishUrl" => nil, "unpublishUrl" => unpublish_event_path(event))

    delete unpublish_event_path(event)
    expect(response).to redirect_to(event_path(event))
    expect(event.reload).not_to be_published
    expect(event.slug).to eq("pizza-party-septembre-2026")
  end

  it "accepte un slug choisi à la publication" do
    post publish_event_path(event), params: { slug: "pizza-party-rentree" }
    expect(event.reload.slug).to eq("pizza-party-rentree")
  end

  it "ouvre un formulaire de création prérempli, sans dates, quand on duplique" do
    team = Team.create!(name: "Accueil")
    anna = Human.create!(name: "Anna")
    event.update!(team: team, organizer_share_percent: 60, price_text: "15 €", notes: "<div>Penser au bois</div>")
    event.event_organizers.create!(human: anna, weight: 2)

    get duplicate_event_path(event)

    expect_inertia.to render_component("events/new")
    expect(inertia.props[:source]).to eq("id" => event.id, "name" => "Pizza party")
    expect(inertia.props[:event]).to include("name" => "Pizza party", "summary" => "Le four est chaud.", "location" => "La grange",
                                             "startsAtDate" => "", "endsAtDate" => "", "slug" => "",
                                             "startsAtTime" => "18:30", "endsAtTime" => "22:00", "priceText" => "15 €",
                                             "teamId" => team.id.to_s, "organizerSharePercent" => "60")
    expect(inertia.props[:event]["notesHtml"]).to include("Penser au bois")
    expect(inertia.props[:organizers]).to eq(["id" => anna.id, "weight" => 2])
    expect(Event.count).to eq(1)
  end

  it "filtre l'index par état de publication" do
    Event.create!(name: "Fête publiée", event_category: category,
                  starts_at: Time.zone.parse("2026-10-01 18:00"), ends_at: Time.zone.parse("2026-10-01 22:00"),
                  published_at: Time.current)

    get events_path(state: "published")
    expect(inertia.props[:events].pluck("name")).to eq(["Fête publiée"])

    get events_path(state: "draft")
    expect(inertia.props[:events].pluck("name")).to eq(["Pizza party"])
  end
end
