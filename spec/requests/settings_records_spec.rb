require "rails_helper"

# Les listes simples de Paramètres (rôles du jour, produits, services, objets en
# location, catégories d'événements) : même parcours pour toutes.
RSpec.describe "Paramètres : les listes simples", type: :request do
  let(:user) { User.create!(email: "parametres@les4sources.be", password: "password123") }
  before { sign_in user }

  {
    role: { name: "Veilleur·euse" },
    product: { name: "Jus de pomme", price: "3.50" },
    service: { name: "Location de draps", price: "12.00" },
    rental_item: { name: "Tonnelle", price: "25.00", stock: "2" },
    event_category: { name: "Concerts", color: "#d97706" }
  }.each do |key, attributes|
    describe key.to_s.pluralize do
      let(:model) { key.to_s.classify.constantize }
      let(:index) { polymorphic_path(model) }

      it "ajoute, modifie et supprime, avec retour à la liste" do
        get polymorphic_path(model, action: :new)
        expect(response).to have_http_status(:ok)
        expect(inertia.props[:persisted]).to be(false)

        post index, params: { key => attributes }
        expect(response).to redirect_to(index)
        record = model.sole
        expect(record.name).to eq(attributes[:name])
        expect(record.price_cents).to eq((attributes[:price].to_f * 100).round) if attributes[:price]

        get index
        # Les types d'événements vivent sous Événements (2026-12-30), le reste sous Paramètres.
        expect(current_sidebar_label).to eq(key == :event_category ? "Événements" : "Paramètres")
        expect(inertia.props.values.grep(Array).flatten.pluck("name")).to include(attributes[:name])

        get polymorphic_path(record, action: :edit)
        expect(inertia.props[:persisted]).to be(true)

        patch polymorphic_path(record), params: { key => { name: "Autre nom" } }
        expect(response).to redirect_to(index)
        expect(record.reload.name).to eq("Autre nom")

        delete polymorphic_path(record)
        expect(response).to redirect_to(index)
        expect(model.count).to eq(0)
      end

      it "dit sous le champ que le nom manque" do
        post index, params: { key => attributes.merge(name: "") }

        expect(response).to redirect_to(polymorphic_path(model, action: :new))
        follow_redirect!
        expect(inertia.props[:errors]["name"]).to be_present
        expect(model.count).to eq(0)
      end
    end
  end
end
