require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# Choix de la catégorie au formulaire séjour : des pastilles (Michael, 2026-07-26).
RSpec.describe "Formulaire séjour — tags de catégorie", type: :request, inertia: true do
  include StayFormHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-chips@les4sources.be", password: "password123") }
  let!(:lodging) { Lodging.create!(name: "Le Grand-Duc", summary: "gîte") }
  let(:arrival) { Date.today + 20 }
  let(:departure) { Date.today + 22 }

  before { sign_in user }

  def create_stay(category: nil)
    draft = Reservations::Draft.new(
      lodging_id: lodging.id, arrival_date: arrival, departure_date: departure,
      adults: 2, first_name: "Alice", last_name: "Martin", email: "alice-chips@example.com"
    )
    builder = Reservations::Builder.new(draft: draft, admin: true, status: "pending", source: "manual")
    builder.run!
    builder.stay.tap { |s| s.update!(category: category) if category }
  end

  def update_params(stay, overrides = {})
    {
      stay: {
        customer_mode: "existing", customer_id: stay.customer_id, new_customer: {},
        arrival_date: arrival.iso8601, departure_date: departure.iso8601,
        adults: 2, children: 0, dogs_count: 0,
        lodging_id: lodging.id, status: "pending"
      }.merge(overrides)
    }
  end

  describe "rendu des tags" do
    let!(:stay) { create_stay(category: "retreat") }

    it "propose toutes les catégories, celle du séjour choisie" do
      expect(form_of(stay)[:initial]["category"]).to eq("retreat")
      expect(choices("categories")).to eq(Stay::CATEGORIES.keys)
    end

    it "n'en choisit aucune quand le séjour n'en a pas" do
      expect(form_of(create_stay)[:initial]["category"]).to eq("")
    end
  end

  describe "soumission" do
    it "persiste la catégorie choisie" do
      stay = create_stay
      patch stay_path(stay), params: update_params(stay, category: "couple")
      expect(response).to redirect_to(recent_stays_path)
      expect(stay.reload.category).to eq("couple")
    end

    it "retire la catégorie via la puce « Aucune » (valeur vide)" do
      stay = create_stay(category: "wedding")
      patch stay_path(stay), params: update_params(stay, category: "")
      expect(stay.reload.category).to be_nil
    end

    # Comportement PRÉEXISTANT (inchangé par les tags) : l'update reconstruit un
    # draft complet, donc un `category` absent des params vaut « aucune » et
    # efface. Le formulaire ne peut pas produire ce cas — la puce « Aucune » est
    # cochée par défaut, une valeur part donc toujours. On le documente ici pour
    # qu'un futur appelant hors formulaire ne s'y laisse pas prendre.
    it "efface la catégorie quand le champ n'est pas soumis du tout" do
      stay = create_stay(category: "wedding")
      patch stay_path(stay), params: update_params(stay)
      expect(stay.reload.category).to be_nil
    end
  end
end
