require "rails_helper"
require Rails.root.join("spec/support/kitchen_board_helpers")

# Cuisine, nouvelle interface (redesign, Michael 2026-10-24) : la phrase du
# jour, les sections en tableau avec les mêmes gestes, demande d'info et à
# couvrir en cartes dans la vue Cuisine.
RSpec.describe "Cuisine — nouvelle interface", type: :request do
  include KitchenBoardHelpers
  include Devise::Test::IntegrationHelpers

  let!(:steph) { Human.create!(name: "Stéphanie Leroy", email: "steph-v2@les4sources.be", status: "active") }
  let(:user) { User.create!(email: "cuisine-v2@les4sources.be", password: "password123", new_interface: true, human_id: steph.id) }
  let(:customer) { Customer.create!(email: "scouts-v2@example.com", first_name: "Scouts", last_name: "Namur") }
  let(:stay) { Stay.create!(customer: customer, source: "manual", status: "pending") }

  before { sign_in user }

  it "dit ce qui attend, propose oui ou non, et range le reste en cartes" do
    stay.meal_orders.create!(kind: "repas", moment: "soir", people: 24, date: Date.current, responsible_human: steph)
    MealOrder.create!(kind: "buffet_vege", moment: "midi", people: 14, date: Date.current, responsible_human: steph,
                      validation: "accepted", status: "confirmed", contact_label: "Yoga Ardennes")
    MealOrder.create!(kind: "gouter", moment: "gouter", people: 25, date: Date.current + 30, responsible_human: steph,
                      validation: "accepted", status: "inquiry", contact_label: "École de Purnode")

    open_board(view: :kitchen)

    expect_inertia.to render_component("kitchen/orders/index")
    expect(board["phrase"]).to eq("Stéphanie, aujourd’hui, 14 couverts prévus, et 24 de plus si tu dis oui.")
    expect(board["waiting"]).to eq(["1 demande à valider"])

    expect(board_orders("to_validate").sole).to include(
      "date" => include("main" => "Ce soir"), "client" => "Scouts Namur", "gestures" => %w[accept_mine refuse],
      "stay" => { "id" => stay.id, "url" => stay_path(stay) }
    )
    expect(board_section("planned")["groups"].sole).to include("title" => "Aujourd’hui", "detail" => include("14 couverts"))
    expect(board_section("inquiry")["layout"]).to eq("cards")
    expect(board_orders("inquiry").sole).to include("client" => "École de Purnode", "explanation" => include("Rien à préparer"))
    # Le goûter compte parmi les repas.
    counts = board["filters"]["items"].to_h { |item| [item["label"], item["count"]] }
    expect(counts).to include("Repas" => 2, "Buffets" => 1, "Apéros" => 0)
    # Les montants restent dans la vue Accueil.
    expect(board["totalCents"]).to be_nil
    expect(board_orders.pluck("priceCents")).to all(be_nil)
  end

  it "garde les gestes de l'accueil et le total dans sa vue" do
    MealOrder.create!(kind: "repas", moment: "midi", people: 10, date: Date.current + 3, responsible_human: steph,
                      validation: "refused", refusal_reason: "En congé", contact_label: "Vero Telle")
    MealOrder.create!(kind: "repas", moment: "soir", people: 6, date: Date.current + 1, responsible_human: steph,
                      validation: "accepted", status: "confirmed", contact_label: "Famille Dubois")

    open_board(view: :reception)

    expect(board["waiting"]).to eq(["1 demande à couvrir"])
    expect(board_orders("to_cover").sole).to include("client" => "Vero Telle", "reason" => "En congé", "gestures" => %w[assign cancel])
    expect(board["totalCents"]).to eq(0) # sans séjour, rien n'est encore facturable

    open_board(view: :out)
    expect(board["archives"].find { |archive| archive["current"] }["label"]).to eq("Annulés")
    expect(board["waiting"]).to be_nil
  end

  it "ramène un geste à la vue d'où il vient, filtres compris" do
    order = stay.meal_orders.create!(kind: "repas", people: 4, status: "inquiry", validation: "accepted", responsible_human: steph)
    from = kitchen_orders_url(view: :reception, origin: "client")

    patch status_kitchen_order_path(order), params: { status: "requested" }, headers: { "HTTP_REFERER" => from }

    expect(response).to redirect_to(from)
  end
end
