require "rails_helper"

# Le fil « Activité récente » quitte le bas du calendrier pour sa page dédiée
# (menu Accueil → Activité récente, 2026-07-20).
RSpec.describe "Activité récente (/recent-activity)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "activity@les4sources.be", password: "password123") }

  before { sign_in user }

  def booking(name: "Feed", **attributes)
    Booking.create!(firstname: name, from_date: Date.new(2027, 1, 8), to_date: Date.new(2027, 1, 10),
                    adults: 1, status: "pending", price_cents: 0, **attributes)
  end

  def activity(record, action, at: 1.minute.ago)
    PublicActivity::Activity.create!(trackable: record, key: "#{record.class.name.underscore}.#{action}", created_at: at)
  end

  def entries = inertia.props[:days].flat_map { |day| day["entries"] }

  # Créer un objet l'inscrit déjà au fil : on repart d'un fil vide.
  def told(record, action)
    PublicActivity::Activity.delete_all
    activity(record, action)
    get "/recent-activity"
    entries.first
  end

  it "raconte une réservation, avec ses dates et le lien vers sa fiche" do
    entry = told(record = booking, "create")

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("pages/recent_activity")
    expect(entry).to include("before" => "Nouvelle réservation pour", "href" => booking_path(record), "icon" => "bed")
    expect(entry["label"]).to eq("Feed")
    expect(entry["detail"]).to include("du 8 au 10 janvier 2027")
  end

  it "dit quand la demande vient du formulaire en ligne" do
    expect(told(booking(platform: "web"), "create")["after"]).to include("formulaire en ligne")
  end

  it "donne le nom en texte seul et la plateforme à part (Airbnb, Booking.com)" do
    expect(told(booking(name: "Monica", platform: "airbnb"), "create")).to include("label" => "Monica", "platform" => "airbnb")
    expect(told(booking(name: "Léa", platform: "bookingdotcom"), "update")).to include("label" => "Léa", "platform" => "bookingdotcom")
    expect(told(booking(name: "Tom", platform: "web"), "update")).to include("label" => "Tom", "platform" => nil)
  end

  it "groupe par jour, du plus récent au plus ancien, et oublie après 14 jours" do
    record = booking
    PublicActivity::Activity.delete_all
    activity(record, "update", at: Time.current)
    activity(record, "update", at: 1.day.ago)
    activity(record, "update", at: 20.days.ago)

    get "/recent-activity"

    expect(inertia.props[:days].map { |day| day["label"] }).to eq(["Aujourd’hui", "Hier"])
  end

  it "garde une suppression, sans lien, et oublie les autres événements de ce qui a disparu" do
    record = booking
    record.soft_delete!(validate: false)

    expect(told(record, "destroy")).to include("label" => "Feed", "after" => "a été supprimée", "href" => nil)
    expect(told(record, "update")).to be_nil
  end

  it "raconte aussi ce qui vit autour d'un rassemblement" do
    human = Human.create!(name: "Malau Test")
    category = GatheringCategory.create!(name: "Réunion", color: "emerald")
    gathering = Gathering.create!(gathering_category: category, name: "Réunion de janvier",
                                  starts_at: Time.zone.local(2027, 1, 11, 9), ends_at: Time.zone.local(2027, 1, 11, 12))
    point = AgendaItem.create!(gathering: gathering, title: "Le poulailler", author: human)
    action = GatheringAction.create!(gathering: gathering, label: "Acheter du grain", assignees: [human])
    decision = Decision.create!(title: "Dix poules", summary: "Pas plus de dix.", taken_at: Time.current, recorded_by: human)
    comment = Comment.create!(commentable: gathering, author: user, body: "On commence à 9h")

    expect(told(gathering, "update")).to include("before" => "Le rassemblement", "label" => "Réunion de janvier", "detail" => "11 janvier 2027")
    expect(told(point, "create")).to include("label" => "Le poulailler", "after" => "par Malau Test", "href" => gathering_path(gathering))
    expect(told(action, "create")).to include("before" => "Action décidée :", "detail" => "Malau Test")
    expect(told(decision, "create")).to include("label" => "Dix poules", "detail" => "Pas plus de dix.")
    expect(told(comment, "create")).to include("detail" => "On commence à 9h", "href" => comment.target_path)
  end

  it "raconte un événement et une réservation d'espaces" do
    event = Event.create!(name: "Fête du four", starts_at: Time.zone.local(2027, 1, 30, 9), ends_at: Time.zone.local(2027, 2, 2, 12),
                          event_category: EventCategory.create!(name: "Fête", color: "amber"))
    spaces = SpaceBooking.create!(firstname: "Chorale", from_date: Date.new(2027, 1, 8), to_date: Date.new(2027, 1, 8), status: "pending")

    expect(told(event, "create")).to include("label" => "Fête du four", "detail" => "du 30 janvier au 2 février 2027")
    expect(told(spaces, "create")).to include("before" => "Nouvelle réservation d’espaces pour", "detail" => "8 janvier 2027")
  end

  it "le calendrier ne porte plus le fil d'activité" do
    get "/"

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Activité récente</h2>")
  end

  it "le menu Accueil contient le lien vers la page" do
    get "/"

    expect(response.body).to include("/recent-activity")
  end
end
