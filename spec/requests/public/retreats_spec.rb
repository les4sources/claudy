require "rails_helper"

# Formulaire public des mises au vert (Michael, 2026-12-22) : disponibilités,
# prix, enregistrement en séjour « en attente » avec souhaits et caution.
RSpec.describe "Formulaire public des mises au vert", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ActiveJob::TestHelper

  before do
    travel_to Time.zone.local(2026, 12, 22, 10)
    Public::RetreatsController::RATE_LIMIT_STORE.clear
  end

  def lodging(name, rooms: 1)
    Lodging.create!(name: name, price_night_cents: 40_000).tap do |lodging|
      rooms.times { |rank| lodging.rooms << Room.create!(name: "#{name} #{rank + 1}", level: 0) }
    end
  end

  let!(:cheveche) { lodging("La Chevêche") }
  let!(:hulotte) { lodging("La Hulotte") }
  let!(:grand_duc) { lodging("Le Grand-Duc") }
  let!(:tiny) { lodging("Tiny house") }
  let!(:petite_salle) { Space.create!(name: "Petite Salle", code: "SAU") }
  let!(:grande_salle) { Space.create!(name: "Grande Salle", code: "TIL") }
  let!(:donkeys) { Experience.create!(name: "Rencontre avec le troupeau d'ânes", fixed_price_cents: 12_000) }
  let!(:disc) { Experience.create!(name: "Découverte du disc-golf", price_cents: 1_000, minimum_price_cents: 5_000) }

  # Mercredi 10 mars 2027.
  let(:choices) do
    {
      formula: "r24", mode: "exact", arrival: "2027-03-10", margin: 2, months: [], moment: "semaine",
      people: 14, sleepers: 13, lodgingId: hulotte.id, facilitator: true, tiny: true, hall: "petite_salle",
      donkeys: true, donkeysDay: 1, tour: false, disc: true, discPeople: 14,
      organization: "La Pépinière", organizationType: "ASBL", firstName: "Camille", lastName: "Dubois",
      email: "camille@example.com", phone: "+32 470 12 34 56", project: "Préparer l'AG"
    }
  end

  def submit(**changes) = post(public_retreat_path, params: { choices: choices.merge(changes) }, as: :json)
  def last_stay = Stay.order(:id).last

  def errors_after_submit
    follow_redirect!
    inertia.props[:errors].to_h.symbolize_keys
  end

  describe "la page" do
    it "donne les formules, les gîtes et les activités qui existent" do
      get public_retreat_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("public/retreats/show")
      catalog = inertia.props[:catalog].deep_symbolize_keys
      expect(catalog[:formulas].pluck(:id)).to eq(%w[jour r24 long])
      expect(catalog[:lodgings].pluck(:name)).to eq(["La Chevêche", "La Hulotte", "Le Grand-Duc"])
      expect(catalog[:experiences].keys).to contain_exactly(:donkeys, :disc)
      expect(catalog[:experiences][:donkeys]).to include(fixedCents: 12_000, priceCents: 0)
      expect(catalog[:meals]).to be_empty
      expect(catalog[:firstDay]).to eq("2026-12-23")
    end

    it "montre les nuits et les jours de salle pris" do
      submit
      get public_retreat_path

      catalog = inertia.props[:catalog].deep_symbolize_keys
      # Une demande en attente ne bloque rien.
      expect(catalog[:lodgings].second[:busy]).to be_empty

      last_stay.update!(status: "confirmed")
      Booking.update_all(status: "confirmed")
      SpaceBooking.update_all(status: "confirmed")
      get public_retreat_path
      catalog = inertia.props[:catalog].deep_symbolize_keys
      expect(catalog[:lodgings].second[:busy]).to eq(["2027-03-10"])
      expect(catalog[:halls].first[:busy]).to eq(%w[2027-03-10 2027-03-11])
    end
  end

  describe "le prix" do
    it "additionne le gîte, la tiny house, la salle en une ligne et les activités" do
      post public_retreat_quote_path, params: { choices: choices }, as: :json

      quote = response.parsed_body
      expect(quote["lines"].pluck("label")).to eq(
        ["La Hulotte · 1 nuit", "Tiny house · 1 nuit", "Petite Salle", "Rencontre avec le troupeau d'ânes", "Découverte du disc-golf · 14 pers."]
      )
      amounts = quote["lines"].pluck("amountCents")
      expect(amounts).to all(be_positive)
      expect(amounts.last(2)).to eq([12_000, 14_000])
      expect(quote["totalCents"]).to eq(amounts.sum)
      expect(quote["perPersonCents"]).to eq((amounts.sum / 14.0).round)
      # L'acompte ne porte que sur l'hébergement et la salle.
      expect(quote["depositCents"]).to eq(amounts.first(3).sum / 2)
      expect(quote["cautionCents"]).to eq(5_000)
      expect(Stay.count).to eq(0)
    end

    it "loue la salle du début à la fin, et les deux au tarif duo" do
      hall_cents = lambda do |hall, **changes|
        post public_retreat_quote_path, params: { choices: choices.merge(hall: hall, **changes) }, as: :json
        response.parsed_body["lines"].third.values_at("label", "amountCents")
      end

      _, small = hall_cents.call("petite_salle")
      _, large = hall_cents.call("grande_salle")
      label, both = hall_cents.call("deux_salles")
      expect(label).to eq("Les 2 salles")
      expect(both).to be_between(large + 1, small + large - 1)
      # Un moment retiré, comme l'envoyait l'ancienne page, ne change plus rien.
      expect(hall_cents.call("petite_salle", slots: { "0" => [], "1" => %w[jour] }).last).to eq(small)
    end

    it "applique le forfait minimum du disc-golf" do
      post public_retreat_quote_path, params: { choices: choices.merge(discPeople: 2) }, as: :json
      expect(response.parsed_body["lines"].last["amountCents"]).to eq(5_000)
    end
  end

  describe "l'envoi" do
    it "crée un séjour en attente, avec ses souhaits, sa caution et sa note" do
      expect { perform_enqueued_jobs { submit } }.to change(Stay, :count).by(1)
      expect(response).to redirect_to(public_retreat_thanks_path)

      stay = last_stay
      expect(stay).to have_attributes(status: "pending", source: "reservation", category: "retreat", linen_included: true,
                                      arrival_date: Date.new(2027, 3, 10), departure_date: Date.new(2027, 3, 11), adults: 14)
      expect(Stays::LodgingBookings.for(stay).main.lodging).to eq(hulotte)
      expect(Stays::LodgingBookings.for(stay).extra.lodging).to eq(tiny)
      expect(SpaceReservation.order(:date).pluck(:date, :duration)).to eq(
        [[Date.new(2027, 3, 10), "fullday"], [Date.new(2027, 3, 11), "day"]]
      )
      expect(stay.activity_wishes.order(:id).pluck(:experience_id, :participants, :wished_on, :starts_at)).to eq(
        [[donkeys.id, 14, Date.new(2027, 3, 11), "10h"], [disc.id, 14, nil, nil]]
      )
      expect(stay.cautions.pluck(:amount_cents)).to eq([5_000])
      expect(stay.internal_notes.to_plain_text).to include("Le 24h résidentiel", "± 2 jours", "ASBL", "dont 13 qui dorment", "Un·e facilitateur·rice", "Préparer l")
    end

    it "réserve les deux salles, et refuse si l'une est prise" do
      submit(hall: "deux_salles")
      expect(SpaceReservation.order(:date, :space_id).pluck(:date, :space_id, :duration)).to match_array(
        [petite_salle, grande_salle].flat_map { |space|
          [[Date.new(2027, 3, 10), space.id, "fullday"], [Date.new(2027, 3, 11), space.id, "day"]]
        }
      )

      SpaceReservation.where(space: petite_salle).delete_all
      SpaceBooking.update_all(status: "confirmed")
      expect { submit(hall: "deux_salles") }.not_to change(Stay, :count)
      expect(errors_after_submit.values.join).to include("n'est plus libre")
    end

    it "écrit au client, au vouvoiement, et à l'équipe" do
      perform_enqueued_jobs { submit }

      client = ActionMailer::Base.deliveries.find { |mail| mail.to == ["camille@example.com"] }
      expect(client.subject).to eq("Votre demande de mise au vert aux 4 Sources")
      text = client.text_part.decoded
      expect(text).to include("72h ouvrées", "Découverte du disc-golf · 14 pers.", "TVA 0 %", "/sejour/#{last_stay.token}")
      expect(text).not_to match(/\b(tu|ton|ta|tes)\b/i)
      team = ActionMailer::Base.deliveries.find { |mail| mail.to != ["camille@example.com"] }
      expect(team.text_part.decoded).to include("ACTIVITÉS SOUHAITÉES", "Rencontre avec le troupeau d'ânes · 14 pers.")
    end

    it "montre la confirmation, une seule fois envoyée depuis ce navigateur" do
      submit
      follow_redirect!
      expect_inertia.to render_component("public/retreats/thanks")
      expect(inertia.props[:firstName]).to eq("Camille")
      expect(inertia.props[:choices].to_h.stringify_keys).to include("arrival" => "2027-03-10", "people" => 14)
      expect(inertia.props[:choices].to_h.stringify_keys.keys).not_to include("project", "email")
    end

    it "renvoie vers le formulaire sans demande envoyée" do
      get public_retreat_thanks_path
      expect(response).to redirect_to(public_retreat_path)
    end

    it "pose la journée au vert avec sa salle, sans gîte" do
      submit(formula: "jour", arrival: "2027-03-13", sleepers: 0, lodgingId: nil, facilitator: false, tiny: false, disc: false)

      expect(response).to redirect_to(public_retreat_thanks_path)
      expect(Booking.count).to eq(0)
      expect(SpaceReservation.pluck(:date, :duration)).to eq([[Date.new(2027, 3, 13), "day"]])
      expect(last_stay.activity_wishes.sole.wished_on).to eq(Date.new(2027, 3, 13))
    end

    it "en flexible, pose le premier créneau libre et le dit dans la note, pas au client" do
      perform_enqueued_jobs { submit(mode: "flexible", arrival: nil, months: ["2027-04"]) }

      expect(last_stay.arrival_date).to eq(Date.new(2027, 4, 5)) # premier lundi d'avril
      expect(last_stay.internal_notes.to_plain_text).to include("DATES À PROPOSER", "avril 2027")
      expect(last_stay.activity_wishes.pluck(:wished_on)).to all(be_nil)
      text = ActionMailer::Base.deliveries.find { |mail| mail.to == ["camille@example.com"] }.text_part.decoded
      expect(text).to include("à convenir ensemble")
      expect(text).not_to include("/sejour/", "5 avril")
    end

    it "ramène le groupe dans les limites du formulaire" do
      submit(people: 40, sleepers: 40, discPeople: 40)
      expect(last_stay.adults).to eq(15)
      expect(last_stay.activity_wishes.order(:id).pluck(:participants)).to eq([15, 15])
    end
  end

  describe "les refus" do
    {
      "un jeudi avec nuit" => [{ arrival: "2027-03-11" }, :dates],
      "une date passée" => [{ arrival: "2026-12-21" }, :dates],
      "aucun mois en flexible" => [{ mode: "flexible", months: [] }, :dates],
      "un e-mail invalide" => [{ email: "camille" }, :email],
      "un téléphone absent" => [{ phone: "" }, :phone],
      "un téléphone incomplet" => [{ phone: "12" }, :phone],
      "une facture sans adresse" => [{ invoiceRequested: true, billingNoVat: true, billingName: "X" }, :billing_address]
    }.each do |situation, (changes, field)|
      it "refuse #{situation}" do
        expect { submit(**changes) }.not_to change(Stay, :count)
        expect(errors_after_submit.keys.map { |key| key.to_s.underscore.to_sym }).to include(field)
      end
    end

    it "refuse un gîte trop petit ou déjà pris" do
      expect { submit(lodgingId: cheveche.id) }.not_to change(Stay, :count)
      expect(errors_after_submit.values.join).to include("trop petit")

      hulotte.unavailabilities.create!(date: Date.new(2027, 3, 11))
      expect { submit }.not_to change(Stay, :count)
      expect(errors_after_submit.values.join).to include("n'est plus libre")
    end

    it "freine les envois en rafale" do
      11.times { submit(email: "") }
      expect(errors_after_submit.values.join).to include("Trop d'envois")
    end
  end

  describe "le numéro de TVA" do
    it "dit le format faux sans interroger VIES" do
      expect(Vies::Client).not_to receive(:check)
      get public_retreat_vat_path, params: { number: "BE0123456789", country: "BE" }
      expect(response.parsed_body).to include("status" => "format")
    end

    it "rend la réponse de VIES et le numéro mis en forme" do
      allow(Vies::Client).to receive(:check).with("BE0123456749").and_return(Vies::Client::Result.new(status: :valid, name: nil))
      get public_retreat_vat_path, params: { number: "0123.456.749", country: "BE" }
      expect(response.parsed_body).to eq("status" => "valid", "number" => "BE0123456749")
    end
  end
end
