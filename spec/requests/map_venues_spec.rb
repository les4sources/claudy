require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 3 — la carte du jour : gîtes et salles reliés à leurs objets,
# occupation au jour choisi, panneau du groupe présent. Lecture seule.
RSpec.describe "Carte du domaine — carte du jour (epic #348, phase 3)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers

  let(:user) { User.create!(email: "agent-jour@les4sources.be", password: "password123") }
  let(:venues) { MapLayer.for_kind(:venues) }
  let(:today) { Date.current }
  let(:square) do
    { "type" => "Polygon",
      "coordinates" => [[[4.905, 50.340], [4.906, 50.340], [4.906, 50.341], [4.905, 50.340]]] }
  end
  let!(:hulotte) do
    lodging = Lodging.create!(name: "La Hulotte", price_night_cents: 48_500)
    lodging.rooms << Room.create!(name: "Mélisse", level: 1)
    lodging
  end
  let!(:grand_duc) do
    lodging = Lodging.create!(name: "Le Grand-Duc", price_night_cents: 90_000)
    LodgingComposition.create!(composite_lodging: lodging, component_lodging: hulotte)
    lodging
  end
  let!(:grande_salle) { Space.create!(name: "Grande Salle", capacity: 1) }

  def build_stay(arrival:, departure:, halls: [])
    draft = Reservations::Draft.new(
      lodging_id: hulotte.id, arrival_date: arrival.iso8601, departure_date: departure.iso8601,
      dogs_count: 0, first_name: "Camille", last_name: "Martin",
      email: "camille@example.com", phone: "+32470112233", halls: halls
    )
    builder = Reservations::Builder.new(draft: draft, admin: true, status: "confirmed", source: "manual")
    builder.run!
    builder.stay
  end

  it "exige une session Devise" do
    get map_occupancy_path(format: :json)
    expect(response).to have_http_status(:unauthorized).or redirect_to(new_user_session_path)
  end

  context "connecté" do
    before { sign_in user }

    it "la page carte ouvre la carte du jour, avec la couche des lieux, à la date demandée" do
      MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                           bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
      get map_path(date: "2026-10-14")
      expect(response).to have_http_status(:ok)
      expect(MapLayer.where(kind: "venues").count).to eq(1)
      expect(inertia.props[:map]["layers"]).to include(a_hash_including("kind" => "venues", "name" => "Hébergements et salles"))
      expect(inertia.props[:map]["date"]).to eq("2026-10-14")
    end

    it "relie un tracé à un gîte, et un seul" do
      post map_features_path, headers: sheet_format, params: {
        map_feature: { map_layer_id: venues.id, geometry: square.to_json, feature_kind: "zone", venue_keys: ["Lodging:#{hulotte.id}"] }
      }
      feature = MapFeature.last
      expect(feature.venues).to eq([hulotte])
      expect(feature.feature_kind).to eq("lodging")

      post map_features_path, headers: sheet_format, params: {
        map_feature: { map_layer_id: venues.id, geometry: square.to_json, venue_keys: ["Lodging:#{hulotte.id}"] }
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(sheet_errors).to include("a déjà son tracé")
    end

    it "n'accepte comme liaison qu'un gîte ou une salle" do
      post map_features_path, headers: sheet_format, params: {
        map_feature: { map_layer_id: venues.id, geometry: square.to_json, venue_keys: ["User:#{user.id}"] }
      }
      feature = MapFeature.last
      expect(feature.venue_keys).to be_empty
      expect(feature.feature_kind).to eq("zone")
    end

    it "la fiche d'un tracé propose les gîtes non tracés, sans le gîte composite" do
      groups = sheet_at(new_map_feature_path(layer_id: venues.id, feature_kind: "zone"))["choices"]["venues"]
      expect(groups.flat_map { |group| group["options"].pluck("label") }).to eq(["La Hulotte", "Grande Salle"])
    end

    it "liste les gîtes et salles restant à tracer" do
      expect(map_data_at(map_venues_todo_path)).to eq("names" => ["La Hulotte", "Grande Salle"])

      venues.map_features.create!(geometry: square, venue_keys: ["Lodging:#{hulotte.id}"])
      venues.map_features.create!(geometry: square, venue_keys: ["Space:#{grande_salle.id}"])
      expect(map_data_at(map_venues_todo_path)).to eq("names" => [])
    end

    it "renvoie l'occupation du jour par objet" do
      feature = venues.map_features.create!(geometry: square, venue_keys: ["Lodging:#{hulotte.id}"])
      build_stay(arrival: today - 1, departure: today + 2)

      get map_occupancy_path(format: :json, date: today.iso8601)
      states = response.parsed_body["states"]
      expect(states[feature.id.to_s]).to eq("state" => "occupied", "label" => "Occupé")

      get map_occupancy_path(format: :json, date: (today + 2).iso8601)
      expect(response.parsed_body["states"][feature.id.to_s]["state"]).to eq("turnover")
    end

    it "une date illisible retombe sur aujourd'hui" do
      get map_occupancy_path(format: :json, date: "n'importe quoi")
      expect(response.parsed_body["date"]).to eq(today.iso8601)
    end

    it "le panneau d'un gîte occupé montre le groupe présent et le lien vers le séjour" do
      feature = venues.map_features.create!(geometry: square, venue_keys: ["Lodging:#{hulotte.id}"])
      stay = build_stay(arrival: today, departure: today + 2)
      stay.update_columns(notes: "Clé sous le pot de romarin") if stay.has_attribute?(:notes)

      sheet_at(map_venue_path(feature, date: today.iso8601))
      expect(sheet).to include("kind" => "venue", "title" => "La Hulotte", "editUrl" => map_feature_path(feature))
      expect(sheet["venues"].sole).to include("name" => "La Hulotte", "free" => nil)
      expect(sheet["venues"].sole["groups"].sole).to include("name" => "Camille Martin", "arriving" => true, "departing" => false,
                                                             "stay" => true, "url" => stay_path(stay))
    end

    it "le panneau d'un gîte libre annonce le prochain séjour" do
      feature = venues.map_features.create!(geometry: square, venue_keys: ["Lodging:#{hulotte.id}"])
      build_stay(arrival: today + 3, departure: today + 5)

      venue = sheet_at(map_venue_path(feature, date: today.iso8601))["venues"].sole
      expect(venue["groups"]).to be_empty
      expect(venue["free"]).to include("label" => "Prochain séjour", "name" => "Camille Martin", "dates" => be_present)
    end

    it "le panneau d'une salle montre la réservation du jour et son créneau" do
      feature = venues.map_features.create!(geometry: square, venue_keys: ["Space:#{grande_salle.id}"])
      build_stay(arrival: today, departure: today + 1,
                 halls: [{ kind: "grande_salle", date: today.iso8601, period: "journee" }])

      venue = sheet_at(map_venue_path(feature, date: today.iso8601))["venues"].sole
      expect(venue["name"]).to eq("Grande Salle")
      expect(venue["groups"].sole).to include("name" => "Camille Martin")
      expect(venue["groups"].sole["facts"].pluck("label")).to include("Créneau")
    end

    it "ne modifie aucun séjour en consultant la carte" do
      feature = venues.map_features.create!(geometry: square, venue_keys: ["Lodging:#{hulotte.id}"])
      stay = build_stay(arrival: today, departure: today + 2)
      expect {
        sheet_at(map_venue_path(feature, date: today.iso8601))
        get map_occupancy_path(format: :json, date: today.iso8601)
      }.not_to(change { [stay.reload.updated_at, Booking.maximum(:updated_at), Reservation.count] })
    end
  end
end
