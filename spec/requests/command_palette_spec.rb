require "rails_helper"
require Rails.root.join("spec/support/stay_form_helpers")

# La palette ⌘K (redesign, Michael 2026-10-29) : un champ pour retrouver un
# séjour, une personne, un écran ou une page du Guide, et lancer les gestes
# fréquents — chaque groupe borné par les droits de la personne.
RSpec.describe "Palette ⌘K", type: :request, inertia: true do
  include StayFormHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "palette@les4sources.be", password: "password123", new_interface: true) }
  let!(:claire) { Customer.create!(email: "claire@example.com", first_name: "Claire", last_name: "Dubois") }

  def groups = response.parsed_body["groups"].pluck("label")
  def item(url) = response.parsed_body["groups"].flat_map { |group| group["items"] }.find { |found| found["url"] == url }
  def text(item) = item["label"].map(&:first).join

  it "trouve le séjour, le client et propose un séjour pour lui" do
    stay = Stay.create!(customer: claire, source: "manual", status: "pre_confirmed",
                        arrival_date: Date.current + 3, departure_date: Date.current + 5)
    sign_in user

    get command_search_path(q: "dub")

    expect(response).to have_http_status(:ok)
    expect(groups).to include("Séjours", "Personnes", "Actions")
    found = item(stay_path(stay))
    expect(found).to include("number" => "##{stay.id}", "status" => hash_including("label" => "Pré-confirmé"))
    expect(text(found)).to eq("Claire Dubois")
    expect(found["label"].select(&:last)).to eq([["Dub", true]])
    expect(item(customer_path(claire))["hint"]).to include("1 séjour")
    expect(text(item(new_stay_path(customer_id: claire.id)))).to eq("Nouveau séjour pour Claire Dubois")
  end

  it "retrouve un séjour par son numéro et un écran de la compta par son nom" do
    stay = Stay.create!(customer: claire, source: "manual", status: "pending")
    sign_in user

    get command_search_path(q: "##{stay.id}")
    expect(item(stay_path(stay))).to be_present

    get command_search_path(q: "grand livre")
    expect(text(item(finance_ledger_path))).to eq("Grand livre")
    expect(item(finance_ledger_path)["hint"]).to include("Toutes les écritures")
  end

  it "sans requête, propose où aller et quoi faire" do
    sign_in user

    get command_search_path

    expect(groups).to eq(["Aller à", "Actions"])
    expect(item(today_path)).to be_present
  end

  it "ne montre ni séjours ni clients à un compte qui ne les lit pas" do
    Stay.create!(customer: claire, source: "manual", status: "pending")
    sign_in User.create!(email: "com-palette@les4sources.be", password: "password123", new_interface: true,
                         access_roles: %w[communication])

    get command_search_path(q: "dubois")

    expect(groups).not_to include("Séjours", "Personnes")
    expect(response.body).not_to include("Claire")
  end

  it "présélectionne le client d'un nouveau séjour" do
    sign_in user

    expect(new_form(customer_id: claire.id)[:initial]["customer"]).to include("id" => claire.id)
  end
end
