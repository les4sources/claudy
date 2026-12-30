require "rails_helper"

# La fiche d'un jour (`pages/day`) : rôles, note pour la veille, chambres et
# espaces occupés.
RSpec.describe "Fiche du jour", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:date) { Date.current + 3 }
  let!(:camille) { Human.create!(name: "Camille Jour", email: "camille-jour@les4sources.be", status: "active") }
  let!(:veille) { Role.create!(name: "Veilleur·euse", role_team: [camille.id.to_s]) }
  let(:user) { User.create!(email: "agent-jour@les4sources.be", password: "password123") }

  before { sign_in user }

  def person = inertia.props[:roles].sole["people"].sole

  it "dit qui dort où, et ce qui reste libre" do
    lodging = Lodging.create!(name: "La Hulotte", price_night_cents: 48_500)
    taken = Room.create!(name: "Lavande", level: 0, code: "LAV")
    Room.create!(name: "Romarin", level: 2)
    lodging.rooms << taken
    booking = Booking.create!(firstname: "Alex", group_name: "Les Randonneurs", lodging: lodging, from_date: date, to_date: date + 1,
                              adults: 2, children: 1, babies: 0, status: "confirmed", booking_type: "lodging", price_cents: 0)
    Reservation.create!(booking: booking, room: taken, date: date)

    get day_details_path(date: date.iso8601)

    expect_inertia.to render_component("pages/day")
    floors = inertia.props[:floors]
    expect(floors.pluck("label")).to eq(["Rez-de-chaussée", "Deuxième étage"])
    expect(floors.first["rooms"].sole["taken"]).to match([a_hash_including("name" => "Les Randonneurs", "detail" => "2 adultes, 1 enfant")])
    expect(floors.last["rooms"].sole["taken"]).to be_empty
  end

  it "s'ouvre même quand une chambre n'a pas de photo" do
    Room.create!(name: "Lavande", level: 0, code: "LAV")
    Room.create!(name: "Tiny", level: 0, code: "TNY")

    get day_details_path(date: date.iso8601)

    expect(response).to have_http_status(:ok)
    photos = inertia.props[:floors].sole["rooms"].to_h { |room| [room["name"], room["photo_url"] || room["photoUrl"]] }
    expect(photos).to match("Lavande" => a_string_including("LAV"), "Tiny" => nil)
  end

  it "fait tourner un rôle : en renfort, au poste, puis libre" do
    states = Array.new(3) do
      post human_roles_path(role_id: veille.id, human_id: camille.id, date: date.iso8601)
      expect(response).to redirect_to(day_details_path(date: date.iso8601))
      follow_redirect!
      person["state"]
    end

    expect(states).to eq(["backup", "selected", nil])
  end

  it "écrit la note, la corrige, et l'efface quand on la vide" do
    post watchman_notes_path, params: { watchman_note: { date: date.iso8601, note: "<p>Laisse la lumière</p>" } }
    note = WatchmanNote.sole
    get day_details_path(date: date.iso8601)
    expect(inertia.props[:note]).to include("saved" => true, "url" => watchman_note_path(note))

    patch watchman_note_path(note), params: { watchman_note: { note: "<p>Ferme le portail</p>" } }
    expect(note.reload.note).to include("Ferme le portail")

    patch watchman_note_path(note), params: { watchman_note: { note: "<p><br></p>" } }
    expect(WatchmanNote.count).to eq(0)
  end

  it "ne garde qu'une note par jour" do
    2.times { |n| post watchman_notes_path, params: { watchman_note: { date: date.iso8601, note: "<p>Note #{n}</p>" } } }

    expect(WatchmanNote.sole.note).to include("Note 1")
  end

  it "ramène au jour même sans date, et depuis l'ancienne adresse du planning" do
    get day_details_path
    expect(response).to redirect_to(day_details_path(date: Date.current.iso8601))

    get human_roles_path
    expect(response).to redirect_to(day_details_path(date: Date.current.iso8601))
  end

  it "se lit sans rien changer quand on ne peut pas écrire" do
    user.update!(access_roles: %w[communication])

    get day_details_path(date: date.iso8601)

    expect(inertia.props[:editable]).to be(false)
  end
end
