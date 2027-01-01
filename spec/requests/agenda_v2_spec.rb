require "rails_helper"

# Agenda en rubans de la nouvelle interface (redesign, Michael 2026-10-24) :
# une bande par séjour, de l'après-midi de l'arrivée au matin du départ, le
# jour choisi dans un tiroir en bas, la liste des jours sur téléphone. Écran React :
# on lit ce que Rails lui envoie (`Agenda::PageProps`), son rendu est testé par
# `app/frontend/pages/pages/calendar.test.tsx`.
RSpec.describe "Agenda en rubans", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:human) { Human.create!(name: "Malau Hulet", email: "malau@les4sources.be") }
  let(:user) { User.create!(email: "agenda-v2@les4sources.be", password: "password123", human_id: human.id) }
  let(:lodging) { Lodging.create!(name: "La Chevêche", available_for_bookings: true) }
  let(:romarin) { Room.create!(name: "Romarin", code: "ROM", level: 1) }
  let(:balsamine) { Room.create!(name: "Balsamine", code: "BAL", level: 1) }
  # Un mercredi au milieu du mois : la semaine affichée est connue d'avance.
  let(:month) { Date.new(2026, 10, 1) }

  before do
    LodgingRoom.create!(lodging: lodging, room: romarin)
    LodgingRoom.create!(lodging: lodging, room: balsamine)
    sign_in user
  end

  def stay_in(name:, arrival:, departure:, status: "confirmed", rooms: [romarin], adults: 4)
    customer = Customers::UpsertByEmail.call(email: "#{name.parameterize}@example.com",
                                             attrs: { customer_type: "organization", organization_name: name })
    stay = Stay.create!(customer: customer, source: "manual", status: status,
                        arrival_date: arrival, departure_date: departure)
    booking = Booking.create!(firstname: name, from_date: arrival, to_date: departure, adults: adults,
                              children: 0, babies: 0, status: "confirmed", booking_type: "lodging")
    arrival.upto(departure - 1) { |date| rooms.each { |room| Reservation.create!(booking: booking, room: room, date: date) } }
    StayItem.create!(stay: stay, bookable: booking)
    stay
  end

  def cell(date) = inertia.props[:weeks].flat_map { |week| week["days"] }.find { |day| day["date"] == date }

  it "pose un séjour de l'après-midi de son arrivée au matin de son départ" do
    # Mercredi 21 → samedi 24 octobre 2026 : semaine du lundi 19.
    stay = stay_in(name: "Famille Dubois", arrival: Date.new(2026, 10, 21), departure: Date.new(2026, 10, 24),
                   status: "pre_confirmed")

    get "/", params: { date: month.iso8601, jour: "2026-10-21" }

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("pages/calendar")
    pieces = agenda_ribbons_of(stay)
    expect(pieces.size).to eq(1)
    # Mercredi après-midi = demi-journée 5, samedi matin inclus = 6 demis.
    expect(pieces.first).to include("start" => 5, "span" => 6, "status" => "pre", "href" => "/stays/#{stay.id}")
    expect(pieces.first["label"]).to include("Famille Dubois", "Pré-confirmé", "du 21 octobre au 24 octobre")
    # Ce que lit le mode fusion.
    expect(pieces.first["stay"]).to include("label" => "Famille Dubois", "dates" => be_present)
  end

  it "pose un badge sur les réservations venues d'Airbnb, pas sur les autres" do
    dates = { arrival: Date.new(2026, 10, 21), departure: Date.new(2026, 10, 23) }
    airbnb = stay_in(name: "Venu d'ailleurs", **dates)
    airbnb.stay_items.first.bookable.update!(platform: "airbnb")
    direct = stay_in(name: "Venu de chez nous", rooms: [balsamine], **dates)

    get "/", params: { date: month.iso8601 }

    expect(agenda_ribbons_of(airbnb).first["platform"]).to eq("airbnb")
    expect(agenda_ribbons_of(airbnb).first["label"]).to include("via Airbnb")
    expect(agenda_ribbons_of(direct).first["platform"]).to be_nil
  end

  describe "couleur du lieu" do
    def family_of(pieces) = pieces.first["family"]

    def space_ribbon(title, *space_names)
      date = Date.new(2026, 10, 21)
      booking = SpaceBooking.create!(firstname: title, group_name: title, from_date: date, to_date: date, status: "confirmed")
      space_names.each do |name|
        SpaceReservation.create!(space_booking: booking, space: Space.find_or_create_by!(name: name), date: date)
      end
      -> { agenda_ribbons.select { |ribbon| ribbon["title"].include?(title) } }
    end

    it "distingue la Tiny house, les hébergements, la cuisine et les salles" do
      tiny = Room.create!(name: "Tiny", code: "TNY", level: 0)
      dates = { arrival: Date.new(2026, 10, 21), departure: Date.new(2026, 10, 23) }
      gite = stay_in(name: "Gîte seul", **dates)
      cabane = stay_in(name: "Cabane seule", rooms: [tiny], **dates)
      les_deux = stay_in(name: "Gîte et cabane", rooms: [balsamine, tiny], **dates)
      cuisine = space_ribbon("Tranches", "Cuisine professionnelle")
      salle = space_ribbon("Conférence", "Grande Salle")
      salle_et_cuisine = space_ribbon("Banquet", "Cuisine professionnelle", "Petite Salle")

      get "/", params: { date: month.iso8601 }

      expect(family_of(agenda_ribbons_of(gite))).to eq("lodging")
      expect(family_of(agenda_ribbons_of(cabane))).to eq("tiny")
      expect(family_of(agenda_ribbons_of(les_deux))).to eq("lodging")
      expect(family_of(cuisine.call)).to eq("kitchen")
      expect(cuisine.call.first["detail"]).to eq("Cuisine")
      expect(family_of(salle.call)).to eq("room")
      expect(family_of(salle_et_cuisine.call)).to eq("room")
      # Le dessin : la petite salle, puis la grande.
      expect(salle.call.first["halls"]).to eq([false, true])
      expect(salle_et_cuisine.call.first["halls"]).to eq([true, false])
      expect(cuisine.call.first["halls"]).to eq([])
    end
  end

  # Michael, 2027-01-01 : un groupe de la Hulotte avait reçu tout le Grand-Duc.
  describe "une ligne par gîte" do
    let(:hulotte) { Lodging.create!(name: "La Hulotte", available_for_bookings: true) }
    let(:grand_duc) { Lodging.create!(name: "Le Grand-Duc", available_for_bookings: true) }
    let(:lavande) { Room.create!(name: "Lavande", code: "LAV", level: 2) }
    let(:origan) { Room.create!(name: "Origan", code: "ORI", level: 2) }
    let(:cheveche_rooms) { [romarin, balsamine] }
    let(:hulotte_rooms) { [lavande, origan] }
    let(:from) { Date.new(2026, 10, 21) }

    before do
      hulotte_rooms.each { |room| LodgingRoom.create!(lodging: hulotte, room: room) }
      (cheveche_rooms + hulotte_rooms).each { |room| LodgingRoom.create!(lodging: grand_duc, room: room) }
      [hulotte, lodging].each { |part| LodgingComposition.create!(composite_lodging: grand_duc, component_lodging: part) }
    end

    def show = get("/", params: { date: month.iso8601 })
    def free = inertia.props[:weeks].find { |week| week["days"].first["date"] == "2026-10-19" }["free"]
    def place(stay) = agenda_ribbons_of(stay).first.values_at("lane", "rows", "house", "family", "detail")

    it "pose la Hulotte en haut, la Chevêche en bas, et le Grand-Duc sur les deux" do
      haut = stay_in(name: "En haut", arrival: from, departure: from + 1, rooms: hulotte_rooms)
      bas = stay_in(name: "En bas", arrival: from, departure: from + 1, rooms: cheveche_rooms)
      tout = stay_in(name: "Partout", arrival: from + 1, departure: from + 3, rooms: cheveche_rooms + hulotte_rooms)

      show

      expect(place(haut)).to eq([0, 1, [true, false], "hulotte", "Hulotte seule"])
      expect(place(bas)).to eq([1, 1, [false, true], "cheveche", "Chevêche seule"])
      expect(place(tout)).to eq([0, 2, [true, true], "grandduc", "Grand-Duc entier"])
    end

    it "nomme les chambres quand le gîte n'est pas pris en entier" do
      stay = stay_in(name: "Une chambre", arrival: from, departure: from + 1, rooms: [lavande])

      show

      expect(place(stay)).to eq([0, 1, [true, false], "hulotte", "Hulotte · Lavande"])
    end

    it "dit libre le gîte où personne ne dort, sauf les nuits fermées" do
      stay_in(name: "En haut", arrival: from, departure: from + 1, rooms: hulotte_rooms)
      Unavailability.create!(lodging: lodging, date: from)

      show

      expect(free).to include({ "name" => "Hulotte", "lane" => 0, "start" => 0, "span" => 5 },
                              { "name" => "Hulotte", "lane" => 0, "start" => 7, "span" => 7 },
                              { "name" => "Chevêche", "lane" => 1, "start" => 0, "span" => 5 },
                              { "name" => "Chevêche", "lane" => 1, "start" => 7, "span" => 7 })
    end

    it "laisse la ligne au séjour confirmé et passe dessous une demande pour les mêmes nuits" do
      attente = stay_in(name: "En attente", arrival: from - 1, departure: from + 1, status: "pending", rooms: cheveche_rooms + hulotte_rooms)
      confirme = stay_in(name: "Confirmé", arrival: from, departure: from + 2, rooms: hulotte_rooms)

      show

      expect(place(confirme).first(2)).to eq([0, 1])
      expect(place(attente)).to eq([2, 1, [true, true], "grandduc", "Grand-Duc entier"])
      # Demandée, même en attente : la Chevêche n'est pas dite libre ces nuits-là.
      expect(free.select { |gite| gite["lane"] == 1 }.map { |gite| gite.values_at("start", "span") }).to eq([[0, 3], [7, 7]])
    end

    it "met à part la salle et la Tiny house du même groupe" do
      tiny = Room.create!(name: "Tiny house", code: "TNY", level: -1)
      stay = stay_in(name: "Mise au vert", arrival: from, departure: from + 2, rooms: hulotte_rooms)
      cabane = Booking.create!(firstname: "Mise au vert", from_date: from, to_date: from + 2, adults: 1, children: 0, babies: 0,
                               status: "confirmed", booking_type: "lodging")
      [from, from + 1].each { |date| Reservation.create!(booking: cabane, room: tiny, date: date) }
      StayItem.create!(stay: stay, bookable: cabane)

      show

      expect(agenda_ribbons_of(stay).map { |ribbon| ribbon.values_at("family", "start", "span", "lane") })
        .to contain_exactly(["hulotte", 5, 4, 0], ["tiny", 5, 4, 2])
      expect(inertia.props[:strip]["days"].sum { |day| day["dots"] }).to be <= 3
    end
  end

  it "saute d'un clic jusqu'à trois mois avant ou après le mois affiché" do
    get "/", params: { date: Date.new(2026, 11, 1).iso8601 }

    expect(inertia.props[:title]).to eq("Novembre 2026")
    jump = inertia.props[:jump]
    expect(jump.map { |month| month["label"] }).to eq(["Août", "Sept.", "Oct.", "Nov.", "Déc.", "Jan.", "Fév."])
    expect(jump.first["href"]).to include("date=2026-08-01")
    expect(jump.last["href"]).to include("date=2027-02-01")
    expect(jump.map { |month| month["current"] }).to eq([false, false, false, true, false, false, false])
  end

  it "coupe une bande au changement de semaine et range deux séjours qui se suivent sur la même ligne" do
    first = stay_in(name: "Jean Peeters", arrival: Date.new(2026, 10, 24), departure: Date.new(2026, 10, 27))
    second = stay_in(name: "Camille Leroy", arrival: Date.new(2026, 10, 27), departure: Date.new(2026, 10, 29))

    get "/", params: { date: month.iso8601 }

    pieces = agenda_ribbons_of(first)
    expect(pieces.size).to eq(2)
    expect(pieces.first).to include("contLeft" => false, "contRight" => true)
    expect(pieces.last).to include("contLeft" => true, "contRight" => false)
    # Le mardi 27 : départ le matin, arrivée l'après-midi, même ligne.
    expect(pieces.last).to include("start" => 0, "span" => 3, "lane" => 0)
    expect(agenda_ribbons_of(second).first).to include("start" => 3, "span" => 4, "lane" => 0)
  end

  it "ouvre le jour choisi dans le panneau : arrivées, départs, cuisine et chambres libres, sans montant" do
    stay_in(name: "Les Scouts de Namur", arrival: Date.new(2026, 10, 24), departure: Date.new(2026, 10, 26), adults: 24)
    leaving = stay_in(name: "Atelier Céramique", arrival: Date.new(2026, 10, 22), departure: Date.new(2026, 10, 24),
                      rooms: [balsamine], adults: 12)
    MealOrder.create!(stay: leaving, kind: "repas", moment: "midi", date: Date.new(2026, 10, 24), people: 12,
                      status: "confirmed", skip_notifications: true)

    get "/", params: { date: month.iso8601, jour: "2026-10-24" }

    day = inertia.props[:day]
    expect(day["title"]).to eq("Samedi 24 octobre")
    expect(day["groups"].map { |group| group["title"] }).to eq(%w[Arrivées Départs])
    expect(day["groups"].first["entries"].first).to include("label" => a_string_including("Les Scouts de Namur"), "people" => 24)
    expect(day["groups"].last["entries"].first["label"]).to include("Atelier Céramique")
    expect(day["meals"]).to eq([{ "label" => "Midi", "covers" => 12 }])
    # Romarin est pris par les Scouts, Balsamine s'est libérée le matin.
    expect(day["free"]).to eq("Balsamine")
    expect(day.to_json).not_to include("€")
  end

  it "n'ouvre le tiroir d'office que quand l'adresse nomme un jour" do
    get "/", params: { date: month.iso8601 }
    expect(inertia.props[:opened]).to be(false)

    get "/", params: { date: month.iso8601, jour: "2026-10-21" }
    expect(inertia.props).to include(opened: true, selected: "2026-10-21")
    expect(inertia.props[:day]["title"]).to eq("Mercredi 21 octobre")
  end

  it "ne renvoie pas la grille quand on choisit un jour" do
    get "/", params: { date: month.iso8601, jour: "2026-10-21" },
             headers: { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s,
                        "X-Inertia-Partial-Component" => "pages/calendar", "X-Inertia-Partial-Except" => "weeks,merge" }

    props = response.parsed_body["props"]
    expect(props["day"]["date"]).to eq("2026-10-21")
    expect(props.keys).not_to include("weeks", "merge")
  end

  it "montre le veilleur du jour en avatar, les renforts empilés derrière lui" do
    veille = Role.find_or_create_by!(id: OnCall::Resolver::WATCHMAN_ROLE_ID) { |r| r.name = "Veilleur·euse" }
    date = Date.new(2026, 10, 24)
    HumanRole.create!(human: Human.create!(name: "Olivier"), role: veille, date: date, status: "selected")
    HumanRole.create!(human: Human.create!(name: "Steph"), role: veille, date: date, status: "backup")
    HumanRole.create!(human: Human.create!(name: "Lily"), role: veille, date: date, status: "backup")

    get "/", params: { date: month.iso8601, jour: "2026-10-24" }

    watch = inertia.props[:day]["watch"]
    expect(watch["label"]).to eq("Veille : Olivier · en renfort : Steph et Lily")
    expect(watch["watchers"].map { |person| person["name"] }).to eq(["Olivier"])
    expect(watch["backups"].size).to eq(2)
  end

  it "donne au téléphone, pour chaque jour, qui veille et tous ses renforts" do
    veille = Role.find_or_create_by!(id: OnCall::Resolver::WATCHMAN_ROLE_ID) { |r| r.name = "Veilleur·euse" }
    date = Date.new(2026, 10, 24)
    HumanRole.create!(human: Human.create!(name: "Olivier"), role: veille, date: date, status: "selected")
    %w[Steph Lily Zoé Bastien].each do |name|
      HumanRole.create!(human: Human.create!(name: name), role: veille, date: date, status: "backup")
    end

    get "/", params: { jour: "2026-10-23" }

    before, day = inertia.props[:list].first(2).map { |entry| entry["watch"].transform_values { |people| people.map { |person| person["name"] } } }
    expect(before).to eq("watchers" => [], "backups" => [])
    expect(day["watchers"]).to eq(["Olivier"])
    expect(day["backups"]).to match_array(%w[Steph Lily Zoé Bastien])
  end

  it "pose sous chaque jour ses notes et, à côté de la date, qui veille" do
    veille = Role.find_or_create_by!(id: OnCall::Resolver::WATCHMAN_ROLE_ID) { |r| r.name = "Veilleur·euse" }
    HumanRole.create!(human: Human.create!(name: "Steph"), role: veille, date: Date.new(2026, 10, 21), status: "selected")
    Note.create!(date: Date.new(2026, 10, 21), color: "pink", body: "Matin : bain d’ânes pour un groupe de plaines")

    get "/", params: { date: month.iso8601 }

    day = cell("2026-10-21")
    expect(day["notes"].sole).to include("color" => "pink", "type" => "Activités",
                                         "body" => "Matin : bain d’ânes pour un groupe de plaines")
    expect(day["watch"]).to eq("Veille : Steph")
  end

  describe "notes du jour" do
    let(:from) { "http://www.example.com/?date=2026-10-01&jour=2026-10-21" }

    it "s'écrivent, se corrigent et se retirent, puis on revient au même jour" do
      post "/notes", params: { note: { body: "Clés au bar", color: "blue", date: "2026-10-21" } }, headers: { "Referer" => from }
      expect(response).to redirect_to(from)
      note = Note.last

      patch "/notes/#{note.id}", params: { note: { body: "Clés à l'accueil" } }, headers: { "Referer" => from }
      expect(note.reload.body).to eq("Clés à l'accueil")

      delete "/notes/#{note.id}", headers: { "Referer" => from }
      expect(response).to redirect_to(from)
      expect(Note.exists?(note.id)).to be(false)
    end

    it "disent sous le champ ce qui manque" do
      post "/notes", params: { note: { body: "", color: "blue", date: "2026-10-21" } }, headers: { "Referer" => from }
      follow_redirect!

      expect(Note.count).to eq(0)
      expect(inertia.props[:errors]).to have_key("body").or have_key(:body)
    end

    it "se lisent sans se modifier pour qui n'est pas Sourcier" do
      user.update!(access_roles: ["communication"])
      Note.create!(date: Date.new(2026, 10, 21), body: "Clés au bar")

      get "/", params: { date: month.iso8601, jour: "2026-10-21" }

      expect(cell("2026-10-21")["notes"].sole).to include("body" => "Clés au bar", "url" => nil)
      expect(inertia.props).to include(merge: nil, noteTypes: [])
      expect(inertia.props[:day]["newStayUrl"]).to be_nil
    end
  end

  it "propose d'ajouter un séjour aussi sur un jour passé" do
    # Un séjour s'encode souvent après coup (Michael, 2026-11-05).
    travel_to Date.new(2026, 10, 28) do
      get "/", params: { date: month.iso8601, jour: "2026-10-21" }
    end

    expect(inertia.props[:day]["newStayUrl"]).to eq("/stays/new?date=2026-10-21")
  end

  it "montre les événements et les repas sans séjour" do
    category = EventCategory.create!(name: "Convivialité")
    Event.create!(name: "Pizza Party", starts_at: Time.zone.local(2026, 10, 24, 19), ends_at: Time.zone.local(2026, 10, 24, 23),
                  event_category: category)
    MealOrder.create!(contact_label: "B. Lambert", kind: "repas", moment: "midi", date: Date.new(2026, 10, 31),
                      people: 12, status: "confirmed", skip_notifications: true)

    get "/", params: { date: month.iso8601 }

    expect(agenda_ribbons.find { |ribbon| ribbon["status"] == "event" }).to include("title" => "Pizza Party", "detail" => a_string_including("19h"))
    expect(agenda_ribbons.find { |ribbon| ribbon["status"] == "meal" }).to include("title" => "B. Lambert", "detail" => a_string_including("midi, 12"))
  end

  it "liste sur téléphone les sept jours à partir du jour choisi" do
    stay_in(name: "Chorale du Bocq", arrival: Date.new(2026, 10, 28), departure: Date.new(2026, 10, 29))

    get "/", params: { jour: "2026-10-26" }

    list = inertia.props[:list]
    expect(list.size).to eq(7)
    expect(list.first["title"]).to include("lundi 26")
    entries = list.flat_map { |day| day["entries"] }
    expect(entries.map { |entry| [entry["title"], entry["kind"]] }).to eq([["Chorale du Bocq", "Arrivée"], ["Chorale du Bocq", "Départ"]])
    expect(inertia.props[:strip]["days"].find { |day| day["date"] == "2026-10-26" }).to include("number" => 26)
  end

  # Deux agendas séparés (Michael 2026-11-29) : plus de bascule « Accueil |
  # Sourciers » sur l'agenda du Pôle Accueil ; l'ancienne adresse de la vue
  # Sourciers mène à sa page, en gardant le mois demandé.
  # Semaines passées repliées sur le mois en cours (Michael 2026-11-29), sur
  # les deux agendas, comme l'ancien. Le 29 novembre 2026 (un dimanche), les
  # semaines du 26 octobre au 22 novembre sont passées.
  describe "semaines passées du mois en cours" do
    it "sont repliées sur l'agenda du Pôle Accueil" do
      travel_to(Date.new(2026, 11, 29)) { get "/" }

      expect(inertia.props[:pastWeeks]).to eq(4)
    end

    it "restent dépliées sur un autre mois, ou quand l'adresse nomme un de leurs jours" do
      travel_to(Date.new(2026, 11, 29)) { get "/", params: { date: "2026-10-01" } }
      expect(inertia.props[:pastWeeks]).to eq(0)

      travel_to(Date.new(2026, 11, 29)) { get "/", params: { jour: "2026-11-10" } }
      expect(inertia.props[:pastWeeks]).to eq(0)
    end
  end

  describe "agenda des Sourciers" do
    def days = inertia.props[:months].flat_map { |month| month["days"] }

    it "a sa propre page, sans les séjours" do
      get "/sourciers/agenda", params: { date: "2026-10-12" }

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("sourciers_agenda/show")
      expect(inertia.props[:title]).to eq("Octobre – décembre 2026")
      expect(inertia.props[:months].map { |month| month["name"] }).to eq(%w[Octobre Novembre Décembre])
      expect(inertia.props[:jump].map { |link| link.values_at("label", "href", "current") }).to eq(
        [["Juil. – Sept.", "/sourciers/agenda?date=2026-07-01", false],
         ["Oct. – Déc.", "/sourciers/agenda?date=2026-10-01", true],
         ["Jan. – Mar.", "/sourciers/agenda?date=2027-01-01", false]]
      )
    end

    it "sépare le décor, les périodes et les moments" do
      conges = GatheringCategory.create!(name: "Congés scolaires", color: "bleu ciel", kind: "holiday")
      vacances = GatheringCategory.create!(name: "Vacances", color: "red", kind: "absence")
      chantier = GatheringCategory.create!(name: "Chantier", color: "amber")
      [19, 20, 21].each { |day| Gathering.create!(gathering_category: conges, starts_at: Time.zone.local(2026, 10, day, 8), ends_at: Time.zone.local(2026, 10, day, 16)) }
      Gathering.create!(gathering_category: vacances, name: "Les Dupont", starts_at: Time.zone.local(2026, 10, 30, 12), ends_at: Time.zone.local(2026, 11, 2, 20))
      Gathering.create!(gathering_category: chantier, starts_at: Time.zone.local(2026, 12, 5, 9), ends_at: Time.zone.local(2026, 12, 5, 17), location: "Verger")

      get "/sourciers/agenda", params: { date: "2026-10-12" }

      labels = days.flat_map { |day| day["labels"].map { |label| [day["date"], *label.values_at("kind", "time", "name", "endsOn")] } }
      expect(labels).to eq(
        [["2026-10-19", "backdrop", nil, "Congés scolaires", "21"],
         ["2026-10-30", "presence", nil, "Les Dupont", "2 nov."],
         ["2026-11-01", "presence", nil, "Les Dupont", "2"],
         ["2026-12-05", "moment", "9h", "Chantier", nil]]
      )
      expect(days.select { |day| day["off"] }.map { |day| day["date"] }).to eq(%w[2026-10-19 2026-10-20 2026-10-21])
      expect(days.select { |day| day["bars"].any? }.map { |day| day["date"] }).to eq(%w[2026-10-30 2026-10-31 2026-11-01 2026-11-02])
      moment = days.find { |day| day["date"] == "2026-12-05" }["labels"].sole
      expect(moment).to include("color" => "#b45309")
      expect(moment["details"]).to include("moment" => a_string_including("5 décembre", "de 9h à 17h"), "location" => "Verger")
    end

    it "longe le mois d'un trait pendant le cycle, et seulement pendant" do
      Cycle.create!(name: "Cycle d'automne", start_date: Date.new(2026, 10, 28), end_date: Date.new(2026, 11, 3))

      get "/sourciers/agenda", params: { date: "2026-10-12" }

      along = days.select { |day| day["cycle"] }
      expect(along.map { |day| day["date"] }).to eq((Date.new(2026, 10, 28)..Date.new(2026, 11, 3)).map(&:iso8601))
      expect(along.first["cycle"]).to eq("label" => "Cycle d'automne · 28 oct. → 3 nov.", "first" => true, "last" => false)
      expect(along.last["cycle"]["last"]).to be(true)
    end

    it "se lit sans rien pouvoir y ajouter pour qui n'est pas Sourcier" do
      user.update!(access_roles: ["communication"])

      get "/sourciers/agenda"

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:add]).to be_nil
    end

    it "range les types à ajouter par nature, avec leur heure habituelle" do
      GatheringCategory.create!(name: "Réunion", color: "lime", default_start_time: "09:30", default_duration_minutes: 60)
      GatheringCategory.create!(name: "Vacances", color: "red", kind: "absence")

      get "/sourciers/agenda", params: { date: "2026-10-12" }

      groups = inertia.props[:add]["groups"].map { |group| [group["label"], group["categories"].map { |category| category.values_at("name", "hour") }] }
      expect(groups).to eq([["Rassemblements", [["Réunion", "9h30"]]], ["Absences et gardes", [["Vacances", "à préciser"]]]])
    end

    it "ajoute un rassemblement depuis un jour et revient sur le trimestre affiché" do
      reunion = GatheringCategory.create!(name: "Réunion", color: "lime", default_start_time: "09:00", default_duration_minutes: 60)

      post "/gatherings/quick_create", params: { category_id: reunion.id, date: "2026-10-14", from: "2026-09-01" }

      expect(response).to redirect_to("/sourciers/agenda?date=2026-09-01#jour-2026-10-14")
      expect(Gathering.last.starts_at.to_date).to eq(Date.new(2026, 10, 14))
    end

    it "redirige l'ancienne adresse vers la nouvelle" do
      get "/", params: { view: "organisation", date: "2026-10-12" }

      expect(response).to redirect_to("/sourciers/agenda?date=2026-10-12")
    end

    it "n'est plus proposé en bascule sur l'agenda du Pôle Accueil" do
      get "/"

      expect(Nokogiri::HTML(response.body).css("nav[aria-label='Quel agenda']")).to be_empty
    end
  end
end
