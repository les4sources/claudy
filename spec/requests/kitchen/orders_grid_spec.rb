require "rails_helper"
require Rails.root.join("spec/support/kitchen_board_helpers")
require Rails.root.join("spec/support/stay_sheet_helpers")

# Issue #238 — la grille jours × services, le goûter facturable et la section
# « À couvrir ».
RSpec.describe "Cuisine — grille jours × services", type: :request do
  include KitchenBoardHelpers
  include StaySheetHelpers

  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "cuisine@les4sources.be", password: "password123") }
  let(:lundi) { Date.current.next_occurring(:monday) + 14 }
  let(:vendredi) { lundi + 4 }
  let(:stay) do
    Stay.create!(customer: Customer.create!(first_name: "Groupe", last_name: "Semaine",
                                            email: "groupe@example.com"),
                 status: "pending", arrival_date: lundi, departure_date: vendredi)
  end

  before { sign_in user }

  # Issue #265 : la saisie passe par des BLOCS de prestation. Un bloc unique
  # reproduit exactement la grille de l'issue #238 — c'est ce que ce fichier
  # continue de vérifier, plus le cas à plusieurs blocs.
  def grid_params(cells, overrides = {})
    prestation_params([{ cells: cells }.merge(overrides)])
  end

  def prestation_params(blocks)
    { meal_order: { stay_id: stay.id },
      prestations: blocks.each_with_index.to_h { |block, index|
        cells = block.fetch(:cells, {})
        attrs = { kind: "repas", people: 8, status: "requested",
                  notes: "Sans gluten" }.merge(block.except(:cells))
        [index.to_s, attrs.merge(grid: cells)]
      } }
  end

  # Le cas réel de Michael : lundi midi → vendredi midi, tous les services.
  # Cinq midis, quatre goûters et quatre soirs — treize services (l'issue en
  # annonce quatorze, mais le vendredi soir le groupe est parti).
  def tous_les_services
    cells = {}
    (lundi..vendredi).each_with_index do |day, index|
      moments = if index.zero? then %w[midi gouter soir]
                elsif day == vendredi then %w[midi]
                else %w[midi gouter soir]
                end
      cells[day.iso8601] = moments.index_with { "1" }
    end
    cells
  end

  describe "GET /kitchen/orders/new" do
    it "donne les jours de la grille quand le séjour porte ses deux dates, départ inclus" do
      get new_kitchen_order_path(stay_id: stay.id)

      expect(response).to have_http_status(:ok)
      days = inertia.props[:stay]["days"]
      expect(days.pluck("date")).to eq((lundi..vendredi).map(&:iso8601))
      expect(days.first["edge"]).to eq("arrivée")
      expect(days.last["edge"]).to eq("départ")
    end

    # Choisir le séjour dans la recherche ouvre sa grille tout de suite.
    it "donne aussi les jours dans la recherche" do
      stay
      get stay_search_kitchen_orders_path(q: "Semaine")

      expect(response.parsed_body.sole["days"].size).to eq(5)
    end

    it "retombe sur date + moment uniques pour un séjour sans dates" do
      sans_dates = Stay.create!(customer: Customer.create!(first_name: "Sans", last_name: "Dates",
                                                           email: "sd@example.com"),
                                status: "pending")

      get new_kitchen_order_path(stay_id: sans_dates.id)

      expect(inertia.props[:stay]["days"]).to eq([])
    end

    it "ne propose plus le type « trio », mais donne son prix et celui du goûter" do
      get new_kitchen_order_path(stay_id: stay.id)

      expect(inertia.props[:options]["kinds"].pluck("value")).to include("repas")
      expect(inertia.props[:options]["kinds"].pluck("value")).not_to include("trio")
      expect(inertia.props[:trioCents]).to eq(35_00)
      expect(inertia.props[:gouterCents]).to be_positive
    end
  end

  describe "POST /kitchen/orders en mode grille" do
    it "crée exactement une ligne par case cochée, avec sa date et son moment" do
      expect { post kitchen_orders_path, params: grid_params(tous_les_services) }
        .to change(MealOrder, :count).by(13)

      expect(response).to redirect_to(kitchen_orders_path)
      lignes = stay.meal_orders.chronological
      expect(lignes.where(date: vendredi).pluck(:moment)).to eq(["midi"])
      expect(lignes.where(date: lundi).pluck(:moment)).to match_array(%w[midi gouter soir])
    end

    it "applique le type, les convives et les précisions à toutes les lignes" do
      post kitchen_orders_path, params: grid_params(tous_les_services)

      expect(stay.meal_orders.pluck(:people).uniq).to eq([8])
      expect(stay.meal_orders.pluck(:notes).uniq).to eq(["Sans gluten"])
    end

    it "crée une ligne `gouter` pour la case Goûter et `repas` pour midi et soir" do
      post kitchen_orders_path, params: grid_params(
        { lundi.iso8601 => { "midi" => "1", "gouter" => "1", "soir" => "1" } }
      )

      expect(stay.meal_orders.where(kind: "gouter").count).to eq(1)
      expect(stay.meal_orders.where(kind: "repas").pluck(:moment)).to match_array(%w[midi soir])
    end

    it "totalise le séjour au prix de formule, remise comprise" do
      post kitchen_orders_path, params: grid_params(tous_les_services)

      # 4 journées complètes à 35 €/pers + le midi du vendredi à 15 €/pers, × 8.
      attendu = ((4 * 35_00) + 15_00) * 8
      expect(stay.reload.meal_orders.billable.sum(:price_cents)).to eq(attendu)
    end

    it "n'enregistre rien et affiche une erreur si aucune case n'est cochée" do
      expect { post kitchen_orders_path, params: grid_params({}) }
        .not_to change(MealOrder, :count)

      expect(response).to redirect_to(new_kitchen_order_path)
      follow_redirect!
      expect(inertia.props[:errors]["base"]).to include("Prestation 1 : coche au moins un service")
    end

    it "n'invente pas de goûter pour un buffet" do
      post kitchen_orders_path, params: grid_params(
        { lundi.iso8601 => { "midi" => "1", "gouter" => "1" } }, kind: "buffet_vege"
      )

      expect(stay.meal_orders.pluck(:kind).uniq).to eq(["buffet_vege"])
    end
  end

  describe "POST /kitchen/orders à plusieurs prestations (issue #265)" do
    it "crée les lignes des trois blocs en une seule saisie" do
      expect {
        post kitchen_orders_path, params: prestation_params([
          { kind: "apero", people: 12, status: "requested",
            cells: { (lundi + 4).iso8601 => { "soir" => "1" } } },
          { kind: "buffet_vege", people: 30, status: "inquiry",
            cells: { (lundi + 1).iso8601 => { "midi" => "1", "soir" => "1" } } },
          { kind: "repas", people: 8, status: "requested",
            cells: { (lundi + 2).iso8601 => { "midi" => "1", "soir" => "1" } } }
        ])
      }.to change(MealOrder, :count).by(5)

      expect(response).to redirect_to(kitchen_orders_path)
      expect(flash[:notice]).to eq("5 service(s) enregistré(s).")
      expect(stay.meal_orders.where(kind: "apero").pluck(:people)).to eq([12])
      expect(stay.meal_orders.where(kind: "buffet_vege").pluck(:status).uniq).to eq(["inquiry"])
      expect(stay.meal_orders.where(kind: "repas").count).to eq(2)
    end

    it "n'enregistre aucun bloc quand l'un est vide, et dit lequel" do
      expect {
        post kitchen_orders_path, params: prestation_params([
          { kind: "apero", people: 12, notes: "Bulles locales",
            cells: { (lundi + 4).iso8601 => { "soir" => "1" } } },
          { kind: "buffet_vege", people: 30, cells: {} }
        ])
      }.not_to change(MealOrder, :count)

      # La saisie reste à l'écran : c'est la page qui la garde (`useForm`).
      follow_redirect!
      expect(inertia.props[:errors]["base"]).to include("Prestation 2 : coche au moins un service")
    end

    it "vaut acceptation cuisine bloc par bloc pour un buffet, jamais pour un repas" do
      steph = Human.create!(name: "Stéphanie", status: "active")

      post kitchen_orders_path, params: prestation_params([
        { kind: "buffet_vege", responsible_human_id: steph.id,
          cells: { (lundi + 1).iso8601 => { "midi" => "1" } } },
        { kind: "repas", responsible_human_id: steph.id,
          cells: { (lundi + 2).iso8601 => { "midi" => "1" } } }
      ])

      expect(stay.meal_orders.where(kind: "buffet_vege").pluck(:validation)).to eq(["accepted"])
      expect(stay.meal_orders.where(kind: "repas").pluck(:validation)).to eq(["pending"])
    end
  end

  # Issue #266 — la saisie prévient la cuisine une seule fois, quel que soit le
  # nombre de cases cochées.
  describe "les emails d'une saisie" do
    let!(:steph) { Human.create!(name: "Stéphanie", email: "steph@les4sources.be", status: "active") }
    let!(:michael) { Human.create!(name: "Michael", email: "michael@les4sources.be", status: "active") }

    before { ActionMailer::Base.deliveries.clear }

    def deliveries = ActionMailer::Base.deliveries

    it "n'en envoie qu'UN pour les treize services de la semaine" do
      expect {
        post kitchen_orders_path,
             params: grid_params(tous_les_services, responsible_human_id: steph.id)
      }.to change { deliveries.size }.by(1)

      expect(deliveries.last.to).to eq(["steph@les4sources.be"])
      expect(deliveries.last.subject).to start_with("13 services — Groupe Semaine —")
    end

    it "en envoie un par destinataire distinct, et rien de plus" do
      expect {
        post kitchen_orders_path, params: prestation_params([
          { kind: "repas", responsible_human_id: steph.id,
            cells: { lundi.iso8601 => { "midi" => "1", "soir" => "1" } } },
          { kind: "buffet_vege", responsible_human_id: michael.id,
            cells: { (lundi + 1).iso8601 => { "midi" => "1", "soir" => "1" } } }
        ])
      }.to change { deliveries.size }.by(2)

      expect(deliveries.map { |m| m.to.first })
        .to match_array(%w[steph@les4sources.be michael@les4sources.be])
    end

    it "n'en envoie AUCUN quand la saisie est refusée" do
      expect {
        post kitchen_orders_path, params: prestation_params([
          { kind: "repas", responsible_human_id: steph.id,
            cells: { lundi.iso8601 => { "midi" => "1" } } },
          { kind: "buffet_vege", responsible_human_id: michael.id, cells: {} }
        ])
      }.not_to change { deliveries.size }
    end

    # Hors saisie groupée — la ligne créée seule garde son email individuel.
    it "laisse une ligne créée hors grille partir en email individuel" do
      expect {
        post kitchen_orders_path, params: {
          meal_order: { stay_id: stay.id, kind: "repas", moment: "midi", date: lundi.iso8601,
                        people: 4, status: "requested", responsible_human_id: steph.id }
        }
      }.to change { deliveries.size }.by(1)

      expect(deliveries.last.subject).to start_with("Repas — Groupe Semaine —")
    end
  end

  describe "la saisie d'un service unique" do
    it "reste possible et n'est pas passée par la grille" do
      expect {
        post kitchen_orders_path, params: {
          meal_order: { stay_id: stay.id, kind: "repas", moment: "midi",
                        date: lundi.iso8601, people: 4, status: "requested" }
        }
      }.to change(MealOrder, :count).by(1)

      expect(MealOrder.last.moment).to eq("midi")
    end
  end

  describe "le formulaire d'édition" do
    it "corrige une ligne : sa date et son moment" do
      order = MealOrder.create!(stay: stay, kind: "repas", moment: "midi", date: lundi,
                                people: 4, status: "requested", skip_notifications: true)

      get edit_kitchen_order_path(order)

      expect(inertia.props[:order]).to include("date" => lundi.iso8601, "moment" => "midi")
    end
  end

  # Un service refusé par la cuisine mais encore à venir est « à couvrir » : il
  # ouvre la vue Accueil, avec son motif, et ne tombe dans « Annulés » qu'une
  # fois passé.
  describe "un service à couvrir" do
    def row_for(order) = board_order(order)

    it "se lit en tête de la vue Accueil, avec son motif et son jour" do
      order = MealOrder.create!(stay: stay, kind: "repas", moment: "midi", date: lundi,
                                people: 4, status: "requested", skip_notifications: true)
      order.refuse!("Steph n'est pas là ce mercredi")

      get kitchen_orders_path(view: :reception)

      expect(board["sections"].first["status"]).to eq("to_cover")
      expect(board_orders("to_cover").sole).to include(
        "id" => order.id, "reason" => "Steph n'est pas là ce mercredi",
        "date" => include("main" => include(I18n.l(lundi, format: "%-d %B")))
      )
    end

    it "ne tombe pas dans « Annulés » tant qu'il est à venir" do
      order = MealOrder.create!(stay: stay, kind: "repas", moment: "midi", date: lundi,
                                people: 4, status: "requested", skip_notifications: true)
      order.refuse!("indisponible")

      get kitchen_orders_path(view: :out)
      expect(row_for(order)).to be_nil

      get kitchen_orders_path(view: :kitchen)
      expect(row_for(order)).to be_present
    end

    it "n'est plus à couvrir quand le client a annulé" do
      order = MealOrder.create!(stay: stay, kind: "repas", moment: "midi", date: lundi,
                                people: 4, status: "requested", skip_notifications: true)
      order.refuse!("indisponible")
      order.update!(status: "cancelled", cancellation_reason: "groupe annulé")

      get kitchen_orders_path(view: :reception)
      expect(row_for(order)).to be_nil

      get kitchen_orders_path(view: :out)
      expect(row_for(order)).to be_present
    end
  end

  describe "la fiche séjour" do
    it "signale les services à couvrir" do
      order = MealOrder.create!(stay: stay, kind: "repas", moment: "midi", date: lundi,
                                people: 4, status: "requested", skip_notifications: true)
      order.refuse!("Steph absente")

      expect(sheet_of(stay)["kitchen"]["uncovered"].sole).to include("reason" => include("Steph absente"))
    end
  end
end
