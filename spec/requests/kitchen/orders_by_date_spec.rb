require "rails_helper"
require Rails.root.join("spec/support/kitchen_board_helpers")

# Epic #321, phase 1 — la page Cuisine se lit par date.
#
# Réunion Pôle Accueil × Cuisine du 2026-09-11. La table était groupée par
# séjour : pour savoir ce qu'on cuisine demain, il fallait la parcourir entière.
# Le groupement disparaît, le client devient une colonne, et l'ordre de lecture
# devient celui du travail.
RSpec.describe "Cuisine — la page se lit par date", type: :request do
  include KitchenBoardHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-kitchen-date@les4sources.be", password: "password123") }
  before { sign_in user }

  let(:godinne) do
    Customer.create!(email: "godinne-date@example.com", customer_type: "organization",
                     organization_name: "École de Godinne")
  end
  let(:scouts) do
    Customer.create!(email: "scouts-date@example.com", customer_type: "organization",
                     organization_name: "Scouts d'Yvoir")
  end

  def stay_for(customer, arrival:)
    Stay.create!(customer: customer, source: "manual", status: "pending",
                 arrival_date: arrival, departure_date: arrival + 2)
  end

  def line(stay, **attrs)
    stay.meal_orders.create!({ kind: "repas", people: 10 }.merge(attrs))
  end

  # « À valider » dans les vues de travail, l'archive sinon.
  def ids_on(view = :kitchen)
    open_board(view: view)
    board["sections"].first.then { |section| section_orders(section).pluck("id") }
  end

  describe "l'ordre de lecture" do
    it "trie par date de service croissante, tous séjours confondus" do
      tot = stay_for(godinne, arrival: Date.current + 5)
      tard = stay_for(scouts, arrival: Date.current + 20)

      # Saisies dans le désordre ET sur deux séjours : c'est exactement le cas
      # que le groupement rendait illisible.
      lointain = line(tard, date: Date.current + 21)
      proche   = line(tot, date: Date.current + 6)
      milieu   = line(tard, date: Date.current + 20)

      expect(ids_on).to eq([proche.id, milieu.id, lointain.id])
    end

    # Une demande dont la date n'est pas fixée est la PLUS urgente à traiter,
    # pas la moins : c'est celle dont on ne sait encore rien.
    it "met les demandes sans date en tête" do
      stay = stay_for(godinne, arrival: Date.current + 5)
      datee = line(stay, date: Date.current + 6)
      sans_date = line(stay, date: nil)

      expect(ids_on).to eq([sans_date.id, datee.id])
    end

    it "garde le tri antichronologique sur les archives" do
      stay = stay_for(godinne, arrival: Date.current - 30)
      vieux = line(stay, date: Date.current - 30, validation: "accepted")
      recent = line(stay, date: Date.current - 3, validation: "accepted")

      expect(ids_on(:past)).to eq([recent.id, vieux.id])
    end
  end

  describe "la table" do
    let!(:stay) { stay_for(godinne, arrival: Date.current + 5) }
    let!(:commande) { line(stay, date: Date.current + 6) }

    it "n'a plus d'en-tête de séjour : une ligne par service" do
      open_board(view: :kitchen)

      expect(board_section("to_validate")["groups"].sole).to include("title" => nil)
      expect(board_orders.pluck("id")).to eq([commande.id])
    end

    # Dans la vue Accueil, une demande en attente de la cuisine se lit d'abord
    # par son âge : c'est là que Malau se demande qui relancer.
    it "porte les colonnes « Demandée le » et « Client », dans l'ordre décrit" do
      open_board(view: :reception)

      expect(board_section("to_validate")["columns"].pluck("title").first(4)).to eq(["Demandée le", "Date", "Client", "Prestation"])
    end

    it "donne le client, son séjour et la date de saisie au format court" do
      open_board(view: :reception)

      expect(board_order(commande)).to include(
        "client" => "École de Godinne", "stay" => include("url" => stay_path(stay)),
        "requestedAt" => I18n.l(commande.created_at.to_date, format: "%-d/%m/%y")
      )
    end

    it "signale une demande qui traîne, jamais une demande déjà tranchée" do
      commande.update_column(:created_at, 20.days.ago)
      open_board(view: :reception)
      expect(board_order(commande)["stale"]).to be(true)

      commande.update!(validation: "accepted")
      open_board(view: :reception)
      expect(board_order(commande)["stale"]).to be(false)
    end
  end

  # Rien de ce qui existait ne doit disparaître en route (Definition of Done de
  # l'epic) : la demande orpheline garde sa pastille et son rattachement.
  describe "une demande sans séjour" do
    let!(:orpheline) do
      MealOrder.create!(kind: "repas", people: 12, date: Date.current + 8,
                        contact_label: "Comité des fêtes", status: "requested",
                        skip_notifications: true)
    end

    it "garde son nom libre, sa pastille et son menu de rattachement" do
      get kitchen_orders_path(view: :reception)

      expect(board_order(orpheline)).to include("client" => "Comité des fêtes", "origin" => include("sans séjour"),
                                                "stay" => nil, "menu" => include("attach" => true))
    end
  end

  # Le sous-total par séjour disparaît avec les groupes ; le total facturable en
  # pied de table, lui, ne bouge pas.
  describe "le total facturable" do
    it "reste affiché dans la vue du Pôle Accueil" do
      stay = stay_for(godinne, arrival: Date.current + 5)
      line(stay, date: Date.current + 6, status: "requested", validation: "accepted",
                 unit_price_cents: 1_500,
                 responsible_human: Human.create!(name: "Stéphanie", email: "steph-date@les4sources.be", status: "active"))

      get kitchen_orders_path(view: :reception)

      expect(board["totalCents"]).to eq(15_000)
    end
  end
end
