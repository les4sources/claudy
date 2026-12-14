require "rails_helper"

# Formulaire séjour admin (Michael 2026-12-14) : « des données du formulaire
# sont perdues quand la validation échoue et que l'utilisateur revient sur le
# formulaire. Ça ne doit jamais arriver. » Et un nouveau client « Organisation »
# sans nom faisait échouer l'enregistrement en erreur générique.
RSpec.describe "Stays — formulaire re-rendu après un échec", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-keep@les4sources.be", password: "password123") }
  before { sign_in user }

  let!(:lodging)  { Lodging.create!(name: "La Hulotte", summary: "gîte") }
  let(:arrival)   { (Date.today + 30).next_occurring(:monday) }
  let(:departure) { arrival + 2 }

  def form
    Nokogiri::HTML(response.body)
  end

  def field_value(name)
    form.at_css(%([name="#{name}"]:not([type=hidden])))&.[]("value")
  end

  def checked?(name, value)
    form.at_css(%(input[name="#{name}"][value="#{value}"]))&.has_attribute?("checked")
  end

  def new_org_params(overrides = {})
    {
      stay: {
        customer_mode: "new",
        new_customer: { first_name: "Léa", last_name: "Durand", email: "lea@example.com", phone: "0470123456",
                        customer_type: "organization", organization_name: "" },
        arrival_date: arrival.iso8601, departure_date: departure.iso8601,
        arrival_time: "15h", departure_time: "11h",
        adults: 12, children: 3, dogs_count: 1,
        group_name: "Classe de 5e",
        lodging_id: lodging.id,
        status: "confirmed", source: "ota", platform: "airbnb",
        force_availability: "1",
        price_override: "1234",
        invoice_status: "requested",
        create_initial_payment: "1", initial_payment_amount: "300",
        internal_notes: "<p>Arrivent en car</p>",
        public_notes: "<div>Bienvenue à vous</div>",
        meals: { "0" => { kind: "", moment: "soir", date: arrival.iso8601, people: "", notes: "Deux végés" } },
        terrasses: { "0" => { date: arrival.iso8601, people: "" } }
      }.deep_merge(overrides)
    }
  end

  describe "nouveau client « Organisation » sans nom" do
    it "refuse l'enregistrement avec un message clair, sans rien créer" do
      expect {
        post stays_path, params: new_org_params
      }.to change(Stay, :count).by(0).and change(Customer, :count).by(0)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Indique le nom du groupe / de l'organisation")
    end

    it "crée le séjour dès que le nom est donné" do
      expect {
        post stays_path, params: new_org_params(new_customer: { organization_name: "École de Godinne" })
      }.to change(Stay, :count).by(1)

      customer = Stay.order(:created_at).last.customer
      expect(customer.customer_type).to eq("organization")
      expect(customer.organization_name).to eq("École de Godinne")
    end

    it "pose le champ du nom sous le contrôle stay-form, qui le rend obligatoire" do
      get new_stay_path
      input = form.at_css('input[name="stay[new_customer][organization_name]"]')
      expect(input["data-stay-form-target"]).to eq("orgName")
      toggle = form.at_css("#new_customer_org_toggle")
      expect(toggle["data-stay-form-target"]).to eq("orgToggle")
      expect(toggle["data-action"]).to include("stay-form#syncOrganizationName")
    end

    it "est aussi refusé à la modification d'un séjour" do
      draft = Reservations::Draft.new(lodging_id: lodging.id, arrival_date: arrival, departure_date: departure,
                                      adults: 2, first_name: "Alice", email: "alice@example.com")
      builder = Reservations::Builder.new(draft: draft, admin: true, status: "pending", source: "manual")
      builder.run!
      stay = builder.stay

      patch stay_path(stay), params: new_org_params(status: "pending", source: "manual", platform: "web")

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Indique le nom du groupe")
      expect(stay.reload.customer.email).to eq("alice@example.com")
    end
  end

  describe "toute la saisie revient dans le formulaire" do
    before { post stays_path, params: new_org_params }

    it "garde le mode « Nouveau client » et ses champs" do
      expect(checked?("stay[customer_mode]", "new")).to be(true)
      expect(checked?("stay[customer_mode]", "existing")).to be(false)
      expect(field_value("stay[new_customer][first_name]")).to eq("Léa")
      expect(field_value("stay[new_customer][last_name]")).to eq("Durand")
      expect(field_value("stay[new_customer][email]")).to eq("lea@example.com")
      expect(field_value("stay[new_customer][phone]")).to eq("0470123456")
      expect(checked?("stay[new_customer][customer_type]", "organization")).to be(true)
    end

    it "garde le séjour, l'attribution, le statut et la case de forçage" do
      expect(field_value("stay[arrival_date]")).to eq(arrival.iso8601)
      expect(field_value("stay[departure_date]")).to eq(departure.iso8601)
      expect(field_value("stay[arrival_time]")).to eq("15h")
      expect(field_value("stay[adults]")).to eq("12")
      expect(field_value("stay[children]")).to eq("3")
      expect(field_value("stay[group_name]")).to eq("Classe de 5e")
      expect(checked?("stay[source]", "ota")).to be(true)
      expect(checked?("stay[platform]", "airbnb")).to be(true)
      expect(checked?("stay[status]", "confirmed")).to be(true)
      expect(form.at_css('input[name="stay[force_availability]"][type=checkbox]')).to have_attribute("checked")
    end

    it "garde le prix, la facture et le paiement initial" do
      expect(field_value("stay[price_override]")).to eq("1234")
      expect(form.at_css('select[name="stay[invoice_status]"] option[selected]')["value"]).to eq("requested")
      expect(form.at_css('input[name="stay[create_initial_payment]"][type=checkbox]')).to have_attribute("checked")
      expect(field_value("stay[initial_payment_amount]")).to eq("300")
    end

    it "garde les deux notes" do
      expect(response.body).to include("Arrivent en car")
      expect(response.body).to include("Bienvenue à vous")
    end

    it "garde les lignes de repas et de terrasse même incomplètes" do
      expect(field_value("stay[meals][0][date]")).to eq(arrival.iso8601)
      expect(field_value("stay[meals][0][notes]")).to eq("Deux végés")
      expect(form.at_css('select[name="stay[meals][0][moment]"] option[selected]')["value"]).to eq("soir")
      expect(field_value("stay[terrasses][0][date]")).to eq(arrival.iso8601)
    end
  end

  it "garde le client existant choisi quand la création échoue" do
    customer = Customer.create!(email: "bob@example.com", first_name: "Bob", last_name: "Leroy", customer_type: "individual")
    Unavailability.create!(lodging: lodging, date: arrival)

    post stays_path, params: { stay: {
      customer_mode: "existing", customer_id: customer.id, new_customer: {},
      arrival_date: arrival.iso8601, departure_date: departure.iso8601,
      adults: 2, children: 0, dogs_count: 0, lodging_id: lodging.id, status: "pending"
    } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(checked?("stay[customer_mode]", "existing")).to be(true)
    expect(form.at_css(%(select[name="stay[customer_id]"] option[value="#{customer.id}"]))).to have_attribute("selected")
  end

  it "à la modification, montre la saisie et non ce qui est enregistré" do
    draft = Reservations::Draft.new(lodging_id: lodging.id, arrival_date: arrival, departure_date: departure,
                                    adults: 2, first_name: "Alice", email: "alice@example.com")
    builder = Reservations::Builder.new(draft: draft, admin: true, status: "pending", source: "manual",
                                        price_override_cents: 50_000)
    builder.run!
    stay = builder.stay
    stay.update!(internal_notes: "<p>Ancienne note</p>")
    other = Customer.create!(email: "carla@example.com", first_name: "Carla", customer_type: "individual")
    Unavailability.create!(lodging: lodging, date: arrival)

    patch stay_path(stay), params: { stay: {
      customer_mode: "existing", customer_id: other.id, new_customer: {},
      arrival_date: arrival.iso8601, departure_date: departure.iso8601,
      adults: 2, children: 0, dogs_count: 0, lodging_id: lodging.id,
      status: "confirmed", price_override: "",
      internal_notes: "<p>Nouvelle note</p>"
    } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Nouvelle note")
    expect(response.body).not_to include("Ancienne note")
    expect(field_value("stay[price_override]")).to be_blank
    expect(checked?("stay[status]", "confirmed")).to be(true)
    expect(form.at_css(%(select[name="stay[customer_id]"] option[value="#{other.id}"]))).to have_attribute("selected")
  end
end
