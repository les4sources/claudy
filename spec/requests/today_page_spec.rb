require "rails_helper"

# Nouvelle interface (redesign, Michael 2026-10-24) : l'interrupteur par
# personne, la coquille (barre latérale, onglets) et l'écran « Aujourd'hui »
# sur de vraies données. L'ancienne interface reste celle par défaut.
RSpec.describe "Nouvelle interface et écran Aujourd'hui", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:human) { Human.create!(name: "Malau Hulet", email: "malau@les4sources.be") }
  let(:user) { User.create!(email: "accueil-v2@les4sources.be", password: "password123", human_id: human.id) }
  let(:room) { Room.create!(name: "Chambre B", code: "CHB", level: 1) }
  let(:today) { Date.current }

  before { sign_in user }

  def stay_with_room(name:, arrival:, departure:, status: "confirmed", adults: 4)
    customer = Customers::UpsertByEmail.call(email: "#{name.parameterize}@example.com",
                                             attrs: { customer_type: "organization", organization_name: name })
    stay = Stay.create!(customer: customer, source: "manual", status: status,
                        arrival_date: arrival, departure_date: departure)
    booking = Booking.create!(firstname: name, from_date: arrival, to_date: departure,
                              adults: adults, children: 0, babies: 0,
                              status: "confirmed", booking_type: "lodging")
    arrival.upto(departure - 1) { |date| Reservation.create!(booking: booking, room: room, date: date) }
    StayItem.create!(stay: stay, bookable: booking)
    stay
  end

  it "ouvre l'app sur Aujourd'hui" do
    get "/"

    expect(shell["homeUrl"]).to eq(today_path)
  end

  it "marque l'écran courant dans la barre latérale" do
    get today_path

    expect(current_sidebar_label).to eq("Aujourd’hui")
  end

  describe "Aujourd'hui" do
    def props = inertia.props

    it "ne compte ni arrivée ni départ pour un client interne, mais garde sa ligne" do
      staying = stay_with_room(name: "Tranches de Vie", arrival: today, departure: today + 1)
      leaving = stay_with_room(name: "Atelier interne", arrival: today - 1, departure: today)
      [staying, leaving].each { |stay| stay.customer.update!(internal: true) }

      get "/aujourdhui"

      expect(props[:figures]["arrivals"]["value"]).to eq(0)
      expect(props[:figures]["departures"]["value"]).to eq(0)
      expect(props[:phrase]).to include("Journée calme")
      expect(props[:entries].map { |entry| entry.values_at("title", "kind") }).to eq([["Tranches de Vie", "Sur place"]])
    end

    it "dit la journée : arrivées, départs, couverts du soir, sans aucun montant" do
      arriving = stay_with_room(name: "Les Scouts de Namur", arrival: today, departure: today + 2, adults: 24)
      stay_with_room(name: "Atelier Céramique", arrival: today - 2, departure: today, adults: 12)
      MealOrder.create!(stay: arriving, kind: "repas", moment: "soir", date: today, people: 24,
                        status: "requested", skip_notifications: true)

      get "/aujourdhui"

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("pages/today")
      expect(props[:phrase]).to eq("Bonjour, Malau. Une arrivée, un départ et 24 couverts ce soir. " \
                                   "La cuisine n’a pas encore répondu pour Les Scouts de Namur.")
      expect(props[:entries].map { |entry| entry.values_at("time", "kind", "title") })
        .to eq([["11h", "Départ", "Atelier Céramique"], ["16h", "Arrivée", "Les Scouts de Namur"]])
      expect(props[:meals].first["status"]).to eq("kind" => "todo", "label" => "À valider")
      expect(props[:figures]["dinner"]).to eq("value" => 24, "sub" => "dont 24 à valider")
      expect(props.to_json).not_to match(/\d\s?€|cents/i)
    end

    it "donne l'adresse du séjour, que l'écran ouvre dans la modale du calendrier" do
      stay = stay_with_room(name: "Famille Dubois", arrival: today, departure: today + 3, status: "pre_confirmed")

      get "/aujourdhui"

      expect(props[:entries].first).to include("stayUrl" => "/stays/#{stay.id}", "status" => { "kind" => "pre", "label" => "Pré-confirmé" })
      expect(props[:entries].first["detail"]).to include("3 nuits")
    end

    it "liste ce qui attend une réponse, avec le lien vers l'écran où l'on répond" do
      stay_with_room(name: "Chorale du Bocq", arrival: today + 5, departure: today + 6, status: "pending")

      get "/aujourdhui"

      expect(props[:todos]).to include(hash_including("title" => "1 demande de séjour sans réponse", "href" => "/stays?status=pending"))
    end

    it "parle d'une journée calme quand personne n'arrive ni ne part" do
      get "/aujourdhui"

      expect(props[:phrase]).to include("Journée calme")
      expect(props[:forMe]).to be_nil
    end

    it "condense le tableau de bord dans « Pour toi » : cuisine à trancher, notifications" do
      chorale = stay_with_room(name: "Chorale du Bocq", arrival: today + 4, departure: today + 5)
      order = MealOrder.create!(stay: chorale, kind: "gouter", moment: "gouter", date: today + 4, people: 18,
                                status: "requested", responsible_human: human, skip_notifications: true)
      Notification.create!(recipient: user, kind: "comment", title: "Olivier a commenté le séjour", url: "/stays")
      olivier = Human.create!(name: "Olivier", email: "olivier@les4sources.be")
      cycle = Cycle.create!(name: "Cycle d'automne", start_date: today - 7, end_date: today + 30)
      CycleAction.create!(human: olivier, cycle: cycle, label: "Relire le contrat", category: :deleguee, delegate_to_human: human)

      get "/aujourdhui"

      expect(props[:forMe]["kitchen"].first).to include("acceptUrl" => accept_kitchen_order_path(order))
      expect(props[:forMe]["kitchen"].first["detail"]).to include("la cuisine attend ta réponse")
      expect(props[:forMe]["items"].map { |item| item["title"] }).to include("Olivier a commenté le séjour")
      expect(props[:cycle]["week"]).to eq("current" => 2, "total" => 6)
      expect(props[:cycle]["delegated"].first["detail"]).to eq("confiée par Olivier")
    end

    it "dit qui veille aujourd'hui, qui est en renfort, et qui veillait hier ou veillera demain" do
      watch = Role.create!(name: "Veilleur·euse")
      members = %w[Béné Gaëlle Olivier Steph].to_h { |name| [name, Human.create!(name: name, email: "#{name.parameterize}@les4sources.be", phone: "0470 12 34 56")] }
      add = ->(name, date, status, **more) { HumanRole.create!(human: members.fetch(name), role: watch, date: date, status: status, **more) }
      add.call("Gaëlle", today, "backup")
      add.call("Béné", today, "selected", phone_holder: true)
      add.call("Steph", today + 1, "selected", phone_holder: true)
      add.call("Olivier", today - 1, "selected")
      add.call("Olivier", today + 1, "backup")
      HumanRole.create!(human: human, role: watch, date: today + 3, status: "selected")

      get "/aujourdhui"

      lines = props[:roles].to_h.transform_values { |roles| roles.map { |role| [role["person"]["name"], role["detail"], role["phone"].present?] } }
      expect(lines).to eq(
        "today" => [["Béné", "Veilleur·euse · a le téléphone", true], ["Gaëlle", "Veilleur·euse · en renfort", false]],
        "yesterday" => [["Olivier", "Veilleur·euse", false]],
        "tomorrow" => [["Steph", "Veilleur·euse", false]]
      )
    end

    it "revient sur Aujourd'hui après avoir dit oui à la cuisine" do
      chorale = stay_with_room(name: "Chorale du Bocq", arrival: today + 4, departure: today + 5)
      order = MealOrder.create!(stay: chorale, kind: "gouter", moment: "gouter", date: today + 4, people: 18,
                                status: "requested", responsible_human: human, skip_notifications: true)

      patch accept_kitchen_order_path(order), headers: { "Referer" => "http://www.example.com/aujourdhui" }

      expect(response).to redirect_to("/aujourdhui")
      expect(order.reload).to be_accepted
    end

    it "s'ouvre au rôle Kid (agenda en lecture) sans la file « À traiter »" do
      kid = User.create!(email: "kid-v2@les4sources.be", password: "password123", access_roles: %w[kid])
      stay_with_room(name: "Chorale du Bocq", arrival: today + 5, departure: today + 6, status: "pending")
      sign_in kid

      get "/aujourdhui"

      expect(response).to have_http_status(:ok)
      expect(props[:todos]).to be_nil
      expect(props[:urls]).to include("newExpenseReport" => nil, "newMissionReport" => nil, "kitchen" => nil)
    end
  end
end
