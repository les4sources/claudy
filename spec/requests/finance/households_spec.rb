require "rails_helper"

# Issue #155 — écrans Finances > Ménages.
RSpec.describe "Finances > Ménages", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }

  before { sign_in user }

  describe "GET /finance/households" do
    it "liste les ménages avec leur composition du jour" do
      household = Household.create!(name: "Famille Chevêche", kind: "resident",
                                    moved_in_on: Date.new(2023, 1, 1))
      household.household_members.create!(name: "Ada", kind: "adult", started_on: Date.new(2023, 1, 1))
      household.household_members.create!(name: "Zoé", kind: "child", started_on: Date.new(2023, 1, 1))

      get finance_households_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/households/index")
      expect(inertia.props[:households].first).to include("name" => "Famille Chevêche", "kind" => "Habitant", "adults" => 1, "children" => 1)
    end
  end

  describe "création" do
    it "crée un ménage avec deux adultes et un enfant" do
      expect {
        post finance_households_path, params: {
          household: {
            name: "Famille Chevêche",
            kind: "resident",
            moved_in_on: "2023-01-01",
            household_members_attributes: {
              "0" => { name: "Ada", kind: "adult", started_on: "2023-01-01" },
              "1" => { name: "Bob", kind: "adult", started_on: "2023-01-01" },
              "2" => { name: "Zoé", kind: "child", started_on: "2025-03-12" }
            }
          }
        }
      }.to change(Household, :count).by(1)

      household = Household.last
      expect(household.household_members.count).to eq(3)
      expect(household.adults_on(Date.new(2026, 1, 1))).to eq(2)
      expect(household.children_on(Date.new(2026, 1, 1))).to eq(1)
      expect(response).to redirect_to(finance_household_path(household))
    end

    it "ignore les lignes de membre laissées vides" do
      post finance_households_path, params: {
        household: {
          name: "Famille Hulotte", kind: "member",
          household_members_attributes: {
            "0" => { name: "Ada", kind: "adult", started_on: "2023-01-01" },
            "1" => { name: "", kind: "adult", started_on: "" },
            "2" => { name: "", kind: "adult", started_on: "" }
          }
        }
      }

      expect(Household.last.household_members.count).to eq(1)
    end

    it "refuse un ménage sans nom" do
      expect {
        post finance_households_path, params: { household: { name: "", kind: "resident" } }
      }.not_to change(Household, :count)

      expect(response).to redirect_to(new_finance_household_path)
    end

    it "dit POURQUOI il refuse, sous le champ fautif" do
      post finance_households_path, params: { household: { name: "", kind: "resident" } }
      follow_redirect!

      expect(inertia.props[:errors].to_h.symbolize_keys).to eq(name: "doit être rempli(e)")
    end

    # Il peut y avoir cinq personnes : l'erreur dit laquelle.
    it "nomme la personne dont la ligne est refusée" do
      expect {
        post finance_households_path, params: {
          household: { name: "Famille Hulotte", kind: "resident",
                       household_members_attributes: { "0" => { name: "Ada", kind: "adult", started_on: "" } } }
        }
      }.not_to change(Household, :count)
      follow_redirect!

      expect(inertia.props[:errors].to_h.symbolize_keys[:members]).to start_with("Ada : ")
    end

    # Le formulaire ne rendait que trois lignes vides : un ménage de cinq
    # demandait deux passages, sans que rien ne le dise. Le serveur, lui, n'a
    # jamais eu de plafond — c'est ce que cette spec verrouille, pendant que le
    # bouton « Ajouter une personne » lève la limite côté écran.
    it "crée un ménage de cinq personnes en une seule soumission" do
      members = %w[Ada Bob Chloé Dan Eve].each_with_index.to_h do |name, index|
        [index.to_s, { name: name, kind: index >= 3 ? "child" : "adult", started_on: "2023-01-01" }]
      end

      post finance_households_path, params: {
        household: { name: "Famille Grand-Duc", kind: "resident", household_members_attributes: members }
      }

      household = Household.last
      expect(household.household_members.count).to eq(5)
      expect(household.adults_on(Date.new(2026, 1, 1))).to eq(3)
      expect(household.children_on(Date.new(2026, 1, 1))).to eq(2)
    end

    # Les lignes ajoutées au clic portent un index horodaté, pas 0..n-1 : si le
    # contrôleur les regroupait mal, deux personnes ajoutées de suite n'en
    # feraient qu'une. On rejoue donc des index non contigus.
    it "accepte des index de membres non contigus, comme ceux ajoutés au clic" do
      post finance_households_path, params: {
        household: {
          name: "Famille Hulotte", kind: "resident",
          household_members_attributes: {
            "0" => { name: "Ada", kind: "adult", started_on: "2023-01-01" },
            "17555512340001" => { name: "Bob", kind: "adult", started_on: "2023-01-01" },
            "17555512340002" => { name: "Chloé", kind: "child", started_on: "2023-01-01" }
          }
        }
      }

      expect(Household.last.household_members.pluck(:name)).to match_array(%w[Ada Bob Chloé])
    end
  end

  describe "formulaire" do
    # La ligne vierge et sa date de présence sont posées par React
    # (`HouseholdForm.test.tsx`).
    it "donne les personnes déjà enregistrées et la date du jour" do
      household = Household.create!(name: "Famille Chevêche", kind: "resident", moved_in_on: Date.new(2023, 4, 1))
      household.household_members.create!(name: "Ada", kind: "adult", started_on: Date.new(2023, 4, 1))

      get edit_finance_household_path(household)

      expect_inertia.to render_component("finance/households/edit")
      expect(inertia.props[:household]).to include("name" => "Famille Chevêche", "movedInOn" => "2023-04-01")
      expect(inertia.props[:household]["members"].first).to include("name" => "Ada", "startedOn" => "2023-04-01", "endedOn" => "")
      expect(inertia.props[:today]).to eq(Date.current.iso8601)
    end
  end

  describe "édition" do
    let(:household) { Household.create!(name: "Famille Chevêche", kind: "resident") }

    it "met à jour le ménage" do
      patch finance_household_path(household), params: {
        household: { name: "Famille Hulotte", kind: "member" }
      }

      expect(household.reload.name).to eq("Famille Hulotte")
      expect(household.kind).to eq("member")
      expect(response).to redirect_to(finance_household_path(household))
    end

    it "relie un membre à sa fiche de l'équipe" do
      human = Human.create!(name: "Robert")
      member = household.household_members.create!(name: "Bob", kind: "adult", started_on: Date.new(2023, 1, 1))

      patch finance_household_path(household), params: {
        household: { name: household.name, kind: household.kind,
                     household_members_attributes: { "0" => { id: member.id, name: "Bob", kind: "adult", human_id: human.id, started_on: "2023-01-01" } } }
      }
      expect(member.reload.human).to eq(human)

      get edit_finance_household_path(household)
      expect(inertia.props[:humans]).to include("value" => human.id.to_s, "label" => "Robert")
      expect(inertia.props[:household]["members"].find { |row| row["id"] == member.id }["humanId"]).to eq(human.id.to_s)
    end

    it "clôt la présence d'un membre sans le supprimer" do
      member = household.household_members.create!(name: "Bob", kind: "adult", started_on: Date.new(2023, 1, 1))

      patch finance_household_path(household), params: {
        household: {
          name: household.name, kind: household.kind,
          household_members_attributes: {
            "0" => { id: member.id, name: "Bob", kind: "adult",
                     started_on: "2023-01-01", ended_on: "2024-06-30" }
          }
        }
      }

      expect(member.reload.ended_on).to eq(Date.new(2024, 6, 30))
      expect(household.adults_on(Date.new(2024, 7, 1))).to eq(0)
    end
  end

  describe "suppression" do
    it "refuse de supprimer un ménage qui porte encore un compte" do
      household = Household.create!(name: "Famille Chevêche", kind: "resident")
      MemberAccount.create!(kind: "household", name: "Chevêche", household_id: household.id)

      delete finance_household_path(household)

      expect(Household.find_by(id: household.id)).to be_present
      expect(flash[:alert]).to be_present
    end

    it "supprime un ménage sans compte" do
      household = Household.create!(name: "Famille Chevêche", kind: "resident")

      delete finance_household_path(household)

      expect(Household.find_by(id: household.id)).to be_nil
    end
  end

  describe "sans authentification" do
    it "redirige vers la connexion" do
      sign_out user

      get finance_households_path

      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
