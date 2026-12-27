require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# Issue #312 — bascule Trix → Lexxy.
#
# La régression la plus probable de la bascule : la note publique d'un séjour était
# pré-remplie via `to_trix_html`, un format propre à Trix. Lexxy consomme le HTML
# canonique d'Action Text. Si on avait gardé `to_trix_html`, rouvrir un séjour avec
# une note publique l'aurait ré-affichée vide ou échappée — et aucun test ne l'aurait vu.
RSpec.describe "Séjours — note publique en Lexxy", type: :request, inertia: true do
  include StayFormHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-lexxy@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:lodging) { Lodging.create!(name: "La Hulotte", summary: "gîte") }
  let(:customer) do
    Customer.create!(email: "lexxy-client@example.com", customer_type: "individual",
                     first_name: "Alice", last_name: "Martin")
  end
  let(:stay) do
    Stay.create!(customer: customer, source: "manual", status: "confirmed",
                 arrival_date: Date.today + 30, departure_date: Date.today + 32)
  end

  it "ré-affiche la note publique existante avec sa mise en forme" do
    stay.update!(public_notes: "<p>Arrivée <strong>après 17 h</strong>.</p>")

    expect(form_of(stay)[:initial]["publicNotes"]).to include("<p>Arrivée <strong>après 17 h</strong>.</p>")
  end
end
