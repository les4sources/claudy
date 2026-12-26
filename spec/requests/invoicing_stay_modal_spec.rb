require "rails_helper"

# Facturation (/invoicing) — le clic sur un séjour OUVRE LA MODALE (Michael
# 2026-08-20). Le lien partait sur le formulaire d'édition, alors qu'on veut
# d'abord LIRE le séjour depuis la file.
RSpec.describe "Facturation — modale séjour", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "factu-modale@les4sources.be", password: "password123") }
  before { sign_in user }

  let(:customer) do
    Customer.create!(email: "factu@example.com", first_name: "Fanny", last_name: "Facture")
  end

  def stay
    @stay ||= Stay.create!(customer: customer, source: "manual", status: "confirmed",
                           arrival_date: Date.today + 3, departure_date: Date.today + 5)
  end

  def booking(invoice_status:, tier: nil, price_cents: 15_000)
    Booking.create!(firstname: "T", group_name: "Chorale de Dinant", adults: 2,
                    from_date: Date.today + 3, to_date: Date.today + 5,
                    status: "confirmed", invoice_status: invoice_status,
                    price_cents: price_cents, tier: tier, stay: stay)
  end

  it "pointe la file « à fournir » sur la fiche du séjour, pas sur le formulaire d'édition" do
    booking(invoice_status: "requested")
    get invoicing_path

    expect(inertia.props[:upcoming].first).to include("stay" => true, "url" => stay_path(stay))
  end

  it "applique la même règle au bloc « sans tarif défini »" do
    booking(invoice_status: "on", tier: Invoicing::Queue::UNDEFINED_TIER, price_cents: 0)
    get invoicing_path

    expect(inertia.props[:unpriced].first).to include("stay" => true, "url" => stay_path(stay))
  end

  it "ouvre sa page pour une réservation sans séjour" do
    old = Booking.create!(firstname: "T", group_name: "Orphelin", adults: 2, from_date: Date.today + 3, to_date: Date.today + 5,
                          status: "confirmed", invoice_status: "requested", price_cents: 15_000)
    get invoicing_path

    expect(inertia.props[:upcoming].first).to include("stay" => false, "url" => booking_path(old))
  end
end
