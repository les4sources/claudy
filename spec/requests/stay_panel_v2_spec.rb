require "rails_helper"

# Fiche séjour en panneau, nouvelle interface (redesign, Michael 2026-10-24) :
# qui et quand, l'étape du dossier, les faits, l'argent et la composition, une
# seule action principale en pied selon le statut. L'ancienne interface garde
# la modale en deux colonnes.
RSpec.describe "Fiche séjour en panneau", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "panneau-sejour@les4sources.be", password: "password123", new_interface: true) }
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

  def panel
    Nokogiri::HTML(response.body).at_css("#stay-details-#{@stay.id}.ui-sd")
  end

  it "montre l'étape du dossier, les faits et le moyen de joindre le client" do
    @stay = stay_with_lodging

    get stay_path(@stay, modal: 1)

    expect(response).to have_http_status(:ok)
    expect(panel).to be_present
    expect(panel.at_css(".ui-sd-over").text).to include("Séjour ##{@stay.id}", "La Chevêche")
    expect(panel.at_css(".ui-sd-when").text).to include("3 nuits", "6 personnes")
    expect(panel.at_css(".ui-sd-steps [aria-current='step']").text).to include("Pré-confirmé", "acompte demandé")
    expect(panel.at_css(".ui-sd-facts").text).to include("2 adultes, 4 enfants", "Claire Dubois")
    expect(panel.at_css(".ui-sd-contact a[href='tel:0478552109']")).to be_present
    expect(panel.at_css(".ui-sd-contact a[href='mailto:claire.dubois@example.com']")).to be_present
    expect(panel.at_css(".ui-sd-items").text).to include("La Chevêche")
    # Le bloc Argent garde sa frame : les activités et la party la rafraîchissent.
    expect(panel.at_css("turbo-frame#stay_#{@stay.id}_payments .ui-sd-money")).to be_present
  end

  it "met une seule action principale en pied, selon le statut" do
    @stay = stay_with_lodging(status: "pending")
    get stay_path(@stay, modal: 1)
    foot = panel.at_css(".ui-sd-foot")
    expect(foot.css(".ui-btn-p").map(&:text)).to eq(["Confirmer le séjour"])
    expect(foot.at_css(".ui-sd-hint").text).to include("Claire Dubois")
    expect(foot.css(".ui-sd-menu-l").text).to include("Pré-confirmer", "Refuser la demande", "Annuler le séjour")

    @stay.update!(status: "canceled")
    get stay_path(@stay, modal: 1)
    expect(panel.at_css(".ui-sd-steps").text).to include("Annulé")
    expect(panel.css(".ui-sd-foot .ui-btn-p").map { |b| b["value"].presence || b.text }).to eq(["Réactiver le séjour"])
  end

  it "range chaque paiement sur une ligne, ses gestes repliés derrière" do
    @stay = stay_with_lodging(status: "confirmed")
    Payment.create!(stay: @stay, amount_cents: 18_361, payment_method: "ota", status: "paid")
    Payment.create!(stay: @stay, amount_cents: 5_000, payment_method: "bank_transfer", status: "pending")

    get stay_path(@stay, modal: 1)

    paid, pending = panel.css(".ui-pay").to_a
    expect(paid.at_css("summary").text).to include("Via Airbnb ou Booking", "Payé", "183,61")
    expect(paid.css(".ui-pay-edit button").map { |b| b.text.strip }).to eq(["Enregistrer", "Repasser en attente", "Supprimer"])
    expect(paid.at_css("details")["open"]).to be_nil
    expect(pending.at_css("summary").text).to include("Virement", "En attente")
    expect(pending.at_css(".ui-pay-from button").text).to include("Marquer payé")
  end

  it "range le type de groupe dans Reporting, pas dans Facturation" do
    @stay = stay_with_lodging(status: "confirmed")

    get stay_path(@stay, modal: 1)

    champ = "select[name='stay[category]']"
    expect(panel.css("section[aria-labelledby='stay-#{@stay.id}-reporting'] #{champ}").size).to eq(1)
    expect(panel.css("section[aria-labelledby='stay-#{@stay.id}-billing'] #{champ}")).to be_empty
  end

  it "laisse modifier la note du client à côté de la note interne" do
    @stay = stay_with_lodging(status: "confirmed")
    @stay.update!(public_notes: "<p>Clés dans le boîtier.</p>")

    get stay_path(@stay, modal: 1)

    note = panel.at_css("turbo-frame#stay_#{@stay.id}_public_notes")
    expect(note.at_css("summary").text).to include("Clés dans le boîtier")
    expect(note.at_css("form")["action"]).to eq(update_public_notes_stay_path(@stay))
    expect(note.at_css("lexxy-editor")["name"]).to eq("stay[public_notes]")
  end

  it "garde la modale en deux colonnes dans l'ancienne interface" do
    user.update!(new_interface: false)
    @stay = stay_with_lodging

    get stay_path(@stay, modal: 1)

    expect(response.body).to include("stay-details-#{@stay.id}", "Pré-confirmer").or include("Confirmer le séjour")
    expect(Nokogiri::HTML(response.body).at_css(".ui-sd")).to be_nil
  end
end
