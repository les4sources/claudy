require "rails_helper"

# Epic #26, Phase 2 — un paiement peut désormais n'avoir aucun booking (séjour
# sans hébergement). L'admin liste TOUS les paiements : sans garde-fou, la liste
# faisait un `booking_path(nil)` et plantait.
RSpec.describe "Admin — paiements sans booking", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent@les4sources.be", password: "password123") }
  let(:customer) { Customer.create!(email: "camping@example.com", customer_type: "individual") }
  # Séjour CONFIRMÉ : depuis le filtre du journal (Michael 2026-08-20), les
  # paiements d'un séjour encore en attente ne sont plus listés — ce spec teste
  # l'absence de booking, pas le filtre (cf. payments_journal_filter_spec).
  let(:stay) do
    Stay.create!(customer: customer, source: "reservation", status: "confirmed",
                 arrival_date: Date.today + 10, departure_date: Date.today + 12,
                 total_amount_cents: 12_000)
  end
  let!(:payment) do
    Payment.create!(stay: stay, amount_cents: 6_000, status: "pending", payment_method: "card")
  end

  before { sign_in user }

  it "affiche la liste des paiements sans planter" do
    get payments_path

    expect(response).to have_http_status(:ok)
    expect(inertia.props[:payments].first["source"]["url"]).to eq(stay_path(stay))
  end

  it "affiche le détail d'un paiement sans booking, rattaché au séjour" do
    get payment_path(payment)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("payments/show")
    expect(inertia.props[:payment]["source"]).to include("type" => "Séjour", "url" => stay_path(stay))
    expect(inertia.props[:payment]["payUrl"]).to end_with(pay_public_payment_path(payment))
  end
end
