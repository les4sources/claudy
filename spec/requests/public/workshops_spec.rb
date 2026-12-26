require "rails_helper"

# Formulaire public des stages et formations (Michael, 2026-12-26) : le moteur
# des mises au vert, avec les règles et les prix de la page du site.
RSpec.describe "Formulaire public des stages", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ActiveJob::TestHelper

  before do
    travel_to Time.zone.local(2026, 12, 26, 10)
    Public::RetreatsController::RATE_LIMIT_STORE.clear
  end

  def lodging(name)
    Lodging.create!(name: name, price_night_cents: 40_000).tap { |lodging| lodging.rooms << Room.create!(name: name, level: 0) }
  end

  let!(:hulotte) { lodging("La Hulotte") }
  let!(:grand_duc) { lodging("Le Grand-Duc") }
  let!(:tiny) { lodging("Tiny house") }
  let!(:petite_salle) { Space.create!(name: "Petite Salle", code: "SAU") }
  let!(:grande_salle) { Space.create!(name: "Grande Salle", code: "TIL") }
  let!(:cuisine) { Space.create!(name: "Cuisine professionnelle", code: "CUI") }
  let!(:donkeys) { Experience.create!(name: "Rencontre avec le troupeau d'ânes", fixed_price_cents: 12_000) }

  # Un week-end d'avril 2027, du vendredi 16 au dimanche 18.
  let(:choices) do
    {
      type: "Yoga ou méditation", name: "Souffle de printemps", formula: "weekend", mode: "exact", arrival: "2027-04-16", margin: 0,
      people: 14, leaders: 2, children: 0, sleepers: 14, campers: 0, lodgingId: hulotte.id, hall: "petite_salle",
      setups: ["Au sol (tapis, coussins)"], catering: "traiteur", organizerType: "Indépendant·e",
      firstName: "Camille", lastName: "Dubois", email: "camille@example.com", phone: "+32 470 12 34 56",
      project: "Deux jours de pratique", recurring: "Oui", shuttle: true
    }
  end

  def submit(**changes) = post(public_workshop_path, params: { choices: choices.merge(changes) }, as: :json)
  def last_stay = Stay.order(:id).last

  def price(**changes)
    post public_workshop_quote_path, params: { choices: choices.merge(changes) }, as: :json
    response.parsed_body
  end

  def errors_after_submit
    follow_redirect!
    inertia.props[:errors].to_h.symbolize_keys
  end

  it "donne les durées, les gîtes, les salles et les activités qui existent" do
    get public_workshop_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("public/workshops/show")
    catalog = inertia.props[:catalog].deep_symbolize_keys
    expect(catalog[:formulas].pluck(:id)).to eq(%w[jour weekend trois_jours semaine libre])
    expect(catalog[:lodgings].pluck(:name)).to eq(["La Hulotte", "Le Grand-Duc"])
    expect(catalog[:halls].pluck(:max)).to eq([20, 80, 80])
    expect(catalog[:experiences].keys).to eq([:donkeys])
    expect(response.body).to include("<title>Organise ton stage")
  end

  describe "le prix, comme sur la page du site" do
    # La Hulotte et la Petite Salle.
    {
      "un week-end" => [{}, 130_000],
      "trois jours en semaine" => [{ formula: "trois_jours", arrival: "2027-04-13" }, 121_000],
      "une semaine" => [{ formula: "semaine", arrival: "2027-04-12" }, 201_500]
    }.each do |situation, (changes, cents)|
      it "compte #{situation}" do
        expect(price(**changes)["totalCents"]).to eq(cents)
      end
    end

    # Le Grand-Duc, les 2 salles et la cuisine pro, en haute puis en basse saison.
    {
      "un week-end" => ["weekend", "2027-04-16", 244_000, "2027-02-05", 210_000],
      "trois jours" => ["trois_jours", "2027-04-13", 202_000, "2027-02-02", 178_000],
      "une semaine" => ["semaine", "2027-04-12", 363_600, "2027-02-01", 320_400]
    }.each do |situation, (formula, high, high_cents, low, low_cents)|
      it "loue La totale pour #{situation}, cuisine comprise d'office" do
        full = { formula: formula, lodgingId: grand_duc.id, hall: "deux_salles", kitchen: false }
        quote = price(**full, arrival: high)
        expect(quote["lines"].pluck("label")).to match([a_string_starting_with("Le Grand-Duc"), "Les 2 salles", "Cuisine professionnelle", "Réduction « La totale »"])
        expect(quote["lines"].pluck("amountCents")).to match([be_positive, be_positive, be_positive, be_negative])
        expect(quote["lines"].sum { |line| line["amountCents"] }).to eq(high_cents)
        expect(quote["totalCents"]).to eq(high_cents)
        expect(price(**full, arrival: low)["totalCents"]).to eq(low_cents)
      end
    end

    it "signale La totale quand elle coûte moins que les choix faits" do
      quote = price(lodgingId: grand_duc.id, hall: "grande_salle", kitchen: true, arrival: "2027-02-05")
      expect(quote["fullPackage"]).to eq("totalCents" => 210_000, "savingCents" => quote["totalCents"] - 210_000)
      expect(quote["fullPackage"]["savingCents"]).to be_positive
      expect(price["fullPackage"]).to be_nil
    end

    it "ajoute les tentes, les draps, la cuisine et les activités, hors acompte pour celles-ci" do
      quote = price(people: 20, campers: 5, linen: true, linenSingle: 4, linenDouble: 1, kitchen: true, donkeys: true, donkeysDay: 1)
      amounts = quote["lines"].to_h { |line| line.values_at("label", "amountCents") }
      expect(amounts).to include("Tentes · 5 pers. × 2 nuits" => 7_500, "Draps, lit simple · 4" => 4_000,
                                 "Draps, lit double · 1" => 2_000, "Rencontre avec le troupeau d'ânes" => 12_000)
      expect(amounts["Cuisine professionnelle"]).to be_positive
      expect(quote["totalCents"]).to eq(amounts.values.sum)
      expect(quote["depositCents"]).to eq((quote["totalCents"] - 12_000) / 2)
    end
  end

  describe "la tiny house, pour l'animation" do
    let(:group) { { people: 17, sleepers: 17, tiny: true, lodgingId: hulotte.id } }

    it "s'ajoute au prix, La totale comprise" do
      nights = Pricing::Catalog.lodging_from_night_cents("Tiny house") * 2
      expect(price(**group)["totalCents"]).to eq(130_000 + nights)
      full = { lodgingId: grand_duc.id, hall: "deux_salles" }
      expect(price(**full, tiny: true)["totalCents"]).to eq(price(**full)["totalCents"] + nights)
    end

    it "libère deux lits au gîte, et a sa propre réservation" do
      expect { submit(**group, tiny: false) }.not_to change(Stay, :count)
      expect { submit(**group) }.to change(Stay, :count).by(1)
      expect(Stays::LodgingBookings.for(last_stay).extra.lodging).to eq(tiny)
      expect(last_stay.internal_notes.to_plain_text).to include("17 personnes, dont 2 pour l'animation, 15 au gîte, 2 dans la tiny house")
      expect(last_stay.total_amount_cents).to eq(price(**group, arrival: "2027-04-23")["totalCents"])
    end

    it "refuse la tiny house déjà prise" do
      submit(**group)
      Booking.update_all(status: "confirmed")
      submit(tiny: true, lodgingId: grand_duc.id, hall: "grande_salle")
      expect(errors_after_submit).to include(tiny: "La tiny house n'est plus libre à tes dates.")
    end
  end

  describe "l'envoi" do
    it "crée un séjour en attente avec tout ce que l'équipe doit savoir" do
      expect { submit(people: 18, campers: 3, children: 2, childrenAges: "8 et 10 ans", donkeys: true, donkeysDay: 1) }
        .to change(Stay, :count).by(1)
      expect(response).to redirect_to(public_workshop_thanks_path)

      stay = last_stay
      expect(stay).to have_attributes(status: "pending", source: "reservation", category: "workshop_retreat",
                                      arrival_date: Date.new(2027, 4, 16), departure_date: Date.new(2027, 4, 18))
      expect(Stays::LodgingBookings.for(stay).main.lodging).to eq(hulotte)
      expect(SpaceReservation.order(:date).pluck(:date, :duration)).to eq(
        [[Date.new(2027, 4, 16), "evening"], [Date.new(2027, 4, 17), "fullday"], [Date.new(2027, 4, 18), "day"]]
      )
      expect(stay.activity_wishes.sole).to have_attributes(participants: 15, wished_on: Date.new(2027, 4, 17), starts_at: "10h")
      expect(stay.internal_notes.to_plain_text).to include(
        "Yoga ou méditation · Souffle de printemps", "Le week-end, 16h → 18h", "18 personnes, dont 2 pour l'animation, 14 au gîte, 3 sous tente, 1 qui ne dorment pas",
        "Enfants ou ados : 2 (8 et 10 ans)", "Au sol", "Un traiteur", "Navette", "Deux jours de pratique"
      )
      expect(Stays::ResponseDeadline.for(stay)).to be_present
      # Le total enregistré est celui qu'on a montré.
      expect(stay.total_amount_cents).to eq(price(people: 18, campers: 3)["totalCents"])
    end

    it "accueille au gîte dès 16h aussi en semaine" do
      submit(formula: "semaine", arrival: "2027-04-12")
      expect(last_stay.internal_notes.to_plain_text).to include("La semaine, 16h → 17h")
    end

    it "réserve les 2 salles et la cuisine avec La totale" do
      submit(lodgingId: grand_duc.id, hall: "deux_salles")
      expect(SpaceReservation.distinct.pluck(:space_id)).to contain_exactly(petite_salle.id, grande_salle.id, cuisine.id)
    end

    it "accepte 50 personnes, 25 en gîte et 25 sous tente" do
      expect { submit(people: 60, sleepers: 30, campers: 30, lodgingId: grand_duc.id, hall: "grande_salle") }.to change(Stay, :count).by(1)
      expect(last_stay.internal_notes.to_plain_text).to include("50 personnes, dont 2 pour l'animation, 25 au gîte, 25 sous tente")
    end

    it "pose une journée sans gîte, avec la soirée si on la demande" do
      submit(formula: "jour", arrival: "2027-04-17", people: 60, hall: "grande_salle", evenings: true)
      expect(Booking.count).to eq(0)
      expect(SpaceReservation.pluck(:date, :duration)).to eq([[Date.new(2027, 4, 17), "fullday"]])
    end

    it "écrit au client, au tutoiement, et à l'équipe" do
      perform_enqueued_jobs { submit }

      client = ActionMailer::Base.deliveries.find { |mail| mail.to == ["camille@example.com"] }
      text = client.text_part.decoded
      expect(text).to include("72h ouvrées", "La Hulotte · 2 nuits", "/sejour/#{last_stay.token}")
      expect(client.subject + text).not_to match(/\b(vous|votre|vos)\b/i)
      expect(ActionMailer::Base.deliveries.size).to eq(2)
    end

    it "montre la confirmation" do
      submit
      follow_redirect!
      expect_inertia.to render_component("public/workshops/thanks")
      expect(inertia.props[:choices].to_h.stringify_keys).to include("arrival" => "2027-04-16", "people" => 14)
      expect(inertia.props[:choices].to_h.stringify_keys.keys).not_to include("project", "email")
    end

    it "en flexible, pose le premier vendredi libre et le dit dans la note" do
      perform_enqueued_jobs { submit(mode: "flexible", arrival: nil, months: ["2027-05"]) }
      expect(last_stay.arrival_date).to eq(Date.new(2027, 5, 7))
      expect(last_stay.internal_notes.to_plain_text).to include("DATES À PROPOSER", "mai 2027")
      text = ActionMailer::Base.deliveries.find { |mail| mail.to == ["camille@example.com"] }.text_part.decoded
      expect(text).not_to include("/sejour/", "7 mai")
    end
  end

  describe "les refus, au tutoiement" do
    {
      "un stage sans type" => [{ type: "" }, :type],
      "un week-end qui commence un samedi" => [{ arrival: "2027-04-17" }, :dates],
      "trois jours en semaine qui finissent un vendredi" => [{ formula: "trois_jours", arrival: "2027-04-14" }, :dates],
      "un vendredi sans son samedi" => [{ formula: "libre", nights: 1 }, :dates],
      "des tentes en février" => [{ arrival: "2027-02-05", people: 16, campers: 2 }, :campers],
      "la Petite Salle pour 30" => [{ people: 30, campers: 16 }, :hall],
      "un gîte trop petit" => [{ people: 20, sleepers: 20 }, :lodgingId],
      "un téléphone absent" => [{ phone: "" }, :phone],
      "une facture sans adresse" => [{ invoiceRequested: true, billingNoVat: true, billingName: "X" }, :billingAddress]
    }.each do |situation, (changes, field)|
      it "refuse #{situation}" do
        expect { submit(**changes) }.not_to change(Stay, :count)
        errors = errors_after_submit
        expect(errors.keys.map { |key| key.to_s.camelize(:lower).to_sym }).to include(field)
        expect(errors.values.join(" ")).not_to match(/\b(vous|votre|vos)\b|(Indiqu|Vérifi|Choisiss)ez/i)
      end
    end

    it "accepte une durée libre qui prend le week-end entier" do
      expect { submit(formula: "libre", nights: 3, arrival: "2027-04-15") }.to change(Stay, :count).by(1)
      expect(last_stay.departure_date).to eq(Date.new(2027, 4, 18))
    end

    it "refuse la cuisine et la salle déjà prises" do
      submit(kitchen: true)
      SpaceBooking.update_all(status: "confirmed")
      expect { submit(lodgingId: grand_duc.id, kitchen: true) }.not_to change(Stay, :count)
      expect(errors_after_submit.values.join).to include("Cette salle n'est plus libre", "La cuisine pro n'est plus libre")
    end
  end

  describe "la cuisine que Tranches de Vie occupe le vendredi" do
    def occupy(date, internal: true)
      customer = Customer.create!(first_name: "Tranches", last_name: "de Vie", email: "boulangerie@example.com", internal: internal)
      booking = SpaceBooking.create!(firstname: "Tranches", lastname: "de Vie", from_date: date, to_date: date, status: "confirmed", price_cents: 0, payment_status: "pending", token: SecureRandom.hex)
      booking.space_reservations.create!(space: cuisine, date: date, duration: "day")
      Stay.create!(customer: customer, arrival_date: date, departure_date: date, status: "confirmed").stay_items.create!(bookable: booking)
    end

    let(:friday) { Date.new(2027, 4, 16) }
    let(:full_package) { { lodgingId: grand_duc.id, hall: "deux_salles" } }

    it "revient au stage dès le soir, La totale comprise, jusqu'à la pré-confirmation" do
      occupy(friday)
      get public_workshop_path
      expect(inertia.props[:catalog].deep_symbolize_keys[:kitchen].values).to all(eq([friday.iso8601]).or(eq([friday])))

      expect { submit(**full_package) }.to change(Stay, :count).by(1)
      expect(SpaceReservation.where(space: cuisine).order(:id).last(3).pluck(:date, :duration).first).to eq([friday, "evening"])
      expect(last_stay.internal_notes.to_plain_text).to include("Cuisine pro : à partir de 18h le vendredi")
      expect(Stays::PreConfirmer.new(stay: last_stay, amount_cents: 10_000).run).to be_truthy
    end

    it "reste prise par un autre groupe, un autre jour, ou au milieu du séjour" do
      occupy(friday, internal: false)
      expect { submit(kitchen: true) }.not_to change(Stay, :count)
      expect(errors_after_submit.values.join).to include("La cuisine pro n'est plus libre")

      Customer.update_all(internal: true)
      expect { submit(kitchen: true, formula: "libre", nights: 3, arrival: "2027-04-15") }.not_to change(Stay, :count)
      SpaceReservation.update_all(date: friday + 1)
      expect { submit(kitchen: true) }.not_to change(Stay, :count)
    end
  end

  it "ne touche pas aux mises au vert, et inversement" do
    submit
    get public_retreat_thanks_path
    expect(response).to redirect_to(public_retreat_path)
  end
end
