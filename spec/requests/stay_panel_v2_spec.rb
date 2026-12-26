require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Les données de la fiche séjour (redesign, Michael 2026-10-24 ; en React
# depuis le 2026-12-26) : qui et quand, l'étape du dossier, les faits, l'argent
# et la composition. Ce qu'elle en montre est testé avec `StaySheet`
# (app/frontend/components/stays/StaySheet.test.tsx).
RSpec.describe "Fiche séjour en panneau", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "panneau-sejour@les4sources.be", password: "password123") }
  let(:customer) do
    Customer.create!(email: "claire.dubois@example.com", first_name: "Claire", last_name: "Dubois", phone: "0478552109")
  end
  let(:lodging) { Lodging.create!(name: "La Chevêche", available_for_bookings: true) }

  before { sign_in user }

  def stay_with_lodging(status: "pre_confirmed")
    stay = Stay.create!(customer: customer, source: "manual", status: status,
                        arrival_date: Date.today + 3, departure_date: Date.today + 6)
    booking = Booking.create!(firstname: "Claire", lastname: "Dubois", from_date: stay.arrival_date, to_date: stay.departure_date,
                              adults: 2, children: 4, babies: 0, status: "confirmed", booking_type: "lodging", lodging: lodging)
    StayItem.create!(stay: stay, bookable: booking)
    stay
  end

  it "montre l'étape du dossier, les faits et le moyen de joindre le client" do
    stay = stay_with_lodging

    expect(sheet_of(stay)).to include("over" => "Séjour ##{stay.id} · La Chevêche", "step" => 1, "deposit" => "acompte demandé",
                                      "when" => include("3 nuits", "6 personnes"))
    expect(sheet["facts"]).to include("people" => "2 adultes, 4 enfants", "customer" => "Claire Dubois")
    expect(sheet["contact"]).to include("phone" => "0478552109", "email" => "claire.dubois@example.com")
    expect(sheet["composition"].sole).to include("title" => "La Chevêche")
  end

  it "donne la même fiche à la page et au panneau, le fil de commentaires sur la page seulement" do
    stay = stay_with_lodging
    get stay_path(stay)

    expect_inertia.to render_component("stays/show")
    expect(inertia.props[:thread]).to be_present
    expect(inertia.props[:sheet]).to eq(sheet_of(stay))
  end

  it "dit, selon le statut, ce que fera l'action principale et ce qui reste possible" do
    stay = stay_with_lodging(status: "pending")
    expect(sheet_of(stay)["actions"]).to include("hint" => include("Claire Dubois"), "preConfirmUrl" => pre_confirm_stay_path(stay),
                                                 "refuseUrl" => refuse_stay_path(stay))

    stay.update!(status: "canceled")
    expect(sheet_of(stay)).to include("canceled" => true)
    expect(sheet["actions"]).to include("refuseUrl" => nil, "preConfirmUrl" => nil)
  end

  it "range chaque paiement sur une ligne, modifiable" do
    stay = stay_with_lodging(status: "confirmed")
    Payment.create!(stay: stay, amount_cents: 18_361, payment_method: "ota", status: "paid")
    Payment.create!(stay: stay, amount_cents: 5_000, payment_method: "bank_transfer", status: "pending")

    paid, pending = sheet_of(stay)["money"]["payments"]
    expect(paid).to include("method" => "Via Airbnb ou Booking", "amount" => include("183,61"), "pending" => false,
                            "edit" => hash_including("amountCents" => 18_361, "deletable" => true))
    expect(pending).to include("method" => "Virement", "pending" => true)
  end

  it "refuse un paiement illisible sans perdre la fiche, et dit pourquoi" do
    stay = stay_with_lodging(status: "confirmed")

    post stay_payments_path(stay), params: { payment: { amount: "", payment_method: "cash", status: "paid" } }, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(sheet_alert).to be_present
    expect(sheet["money"]["payments"]).to be_empty
  end

  it "laisse modifier la note du client à côté de la note interne" do
    stay = stay_with_lodging(status: "confirmed")

    patch update_public_notes_stay_path(stay), params: { stay: { public_notes: "<p>Clés dans le boîtier.</p>" } }, as: :json

    expect(sheet_notice).to eq("Note pour le client enregistrée.")
    expect(sheet["notes"]["public"]["html"]).to include("Clés dans le boîtier.")
    expect(sheet["notes"]["internal"]["html"]).to be_nil
  end
end
