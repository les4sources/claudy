require "rails_helper"

# Fiche client (customers#show) — chaque séjour listé affiche SON STATUT DE
# PAIEMENT (`Stay#payment_status`), au même badge que la page client. Sans lui,
# la liste montre un montant sans jamais dire s'il a été encaissé.
RSpec.describe "Customers#show — statut de paiement des séjours", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:admin)    { User.create!(email: "paiement-fiche@les4sources.be", password: "password123") }
  let(:customer) { Customer.create!(email: "paiement-client@example.com", customer_type: "individual", first_name: "Ada", last_name: "Lovelace") }

  def stay_with(payment_status:, arrival:, amount_cents: 48_500)
    Stay.create!(customer: customer, source: "manual", status: "confirmed",
                 arrival_date: arrival, departure_date: arrival + 2,
                 total_amount_cents: amount_cents, payment_status: payment_status)
  end

  # Un séjour par statut : deux à venir, un passé — la vue rend les deux listes.
  let!(:paid)      { stay_with(payment_status: "paid", arrival: Date.today + 30) }
  let!(:partially) { stay_with(payment_status: "partially_paid", arrival: Date.today + 40) }
  let!(:pending)   { stay_with(payment_status: "pending", arrival: Date.today - 40) }

  before do
    sign_in admin
    get customer_path(customer)
  end

  def payment_of(stay) = (inertia.props[:upcoming] + inertia.props[:past]).find { |row| row["id"] == stay.id }["payment"]

  it "dit où en est le paiement de chaque séjour, à venir ou passé" do
    expect(payment_of(paid)).to include("label" => I18n.t("public.stays.payment_status.paid"))
    expect(payment_of(partially)).to include("label" => I18n.t("public.stays.payment_status.partially_paid"))
    expect(payment_of(pending)).to include("label" => I18n.t("public.stays.payment_status.pending"))
  end

  # Rien à payer = rien à annoncer (Michael 2026-08-24) : un séjour à 0 € reste
  # `pending` par construction, et « En attente de paiement » y annoncerait une
  # dette qui n'existe pas.
  context "séjour à 0 €" do
    let!(:free) { stay_with(payment_status: "pending", arrival: Date.today + 50, amount_cents: 0) }

    it "ne dit rien du paiement" do
      get customer_path(customer)
      expect(payment_of(free)).to be_nil
    end

    it "le dit quand même dès qu'un euro a été encaissé" do
      free.update!(payment_status: "paid")
      get customer_path(customer)
      expect(payment_of(free)).to include("label" => I18n.t("public.stays.payment_status.paid"))
    end
  end
end
