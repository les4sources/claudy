require "rails_helper"

# Filtres de l'index Séjours (Michael 2026-10-15) : statut du dossier et
# « Solde à payer ».
RSpec.describe "Index Séjours — filtres statut et solde", type: :request, inertia: true do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-filtres@les4sources.be", password: "password123") }
  let(:trimestre) { Date.today.beginning_of_quarter }
  before { sign_in user }

  def create_stay(last:, status:, total_cents:, arrival: trimestre + 3)
    customer = Customer.create!(email: "#{last.downcase}@example.com", first_name: "Client", last_name: last)
    Stay.create!(customer: customer, source: "manual", status: status,
                 arrival_date: arrival, departure_date: arrival + 2,
                 total_amount_cents: total_cents)
  end

  let!(:attente)  { create_stay(last: "Attente",  status: "pending",       total_cents: 10_000) }
  let!(:preconf)  { create_stay(last: "Preconf",  status: "pre_confirmed", total_cents: 10_000) }
  let!(:solde)    { create_stay(last: "Solde",    status: "confirmed",     total_cents: 30_000) }
  let!(:paye)     { create_stay(last: "Paye",     status: "confirmed",     total_cents: 20_000) }
  let!(:annule)   { create_stay(last: "Annule",   status: "canceled",      total_cents: 15_000) }
  let!(:historic) { create_stay(last: "Historic", status: "cancelled",     total_cents: 0) }

  before do
    Payment.create!(stay: solde, amount_cents: 10_000, status: "paid", payment_method: "transfer")
    Payment.create!(stay: paye,  amount_cents: 20_000, status: "paid", payment_method: "transfer")
  end

  def noms_affiches
    shown = inertia.props[:stays].map { |stay| stay["name"] }
    %w[Attente Preconf Solde Paye Annule Historic].select { |nom| shown.include?("Client #{nom}") }
  end

  def statut_choisi = inertia.props[:statuses].find { |status| status["current"] }["label"]

  # Un trimestre où l'on peut aller, avec le nombre de séjours qu'on y trouvera.
  def trimestre_compte(numero) = inertia.props[:period]["quarters"][numero - 1].values_at("count", "disabled")

  # Défaut (Michael 2026-10-18) : sans statut dans l'URL, les confirmés.
  it "montre les séjours confirmés par défaut et propose les pastilles" do
    get stays_path
    expect(response).to have_http_status(:ok)
    expect(noms_affiches).to eq(%w[Solde Paye])
    expect(inertia.props[:statuses].map { |status| status["label"] }).to eq(["Tous", "En attente", "Pré-confirmé", "Confirmé", "Annulé"])
    expect(inertia.props[:toggles].map { |chip| chip["label"] }).to eq(["Solde à payer", "Via Semisto"])
    expect(statut_choisi).to eq("Confirmé")
    expect(inertia.props[:dueCents]).to be_nil
  end

  it "« Tous » montre tous les statuts et le reste dans la navigation" do
    get stays_path(status: "all")
    expect(noms_affiches).to eq(%w[Attente Preconf Solde Paye Annule Historic])
    expect(statut_choisi).to eq("Tous")
    expect(inertia.props[:period]["next"]).to include("status=all")
  end

  it "filtre par statut" do
    get stays_path(status: "confirmed")
    expect(noms_affiches).to eq(%w[Solde Paye])
  end

  it "« Annulé » couvre les deux orthographes" do
    get stays_path(status: "canceled")
    expect(noms_affiches).to eq(%w[Annule Historic])
  end

  it "retombe sur le défaut pour un statut inconnu" do
    get stays_path(status: "nimporte")
    expect(noms_affiches).to eq(%w[Solde Paye])
  end

  it "ne garde que les séjours non annulés avec un solde exigible" do
    get stays_path(status: "all", solde: "1")
    expect(noms_affiches).to eq(%w[Attente Preconf Solde])
    expect(inertia.props[:dueCents]).to eq(40_000)
  end

  it "combine statut et solde" do
    get stays_path(status: "confirmed", solde: "1")
    expect(noms_affiches).to eq(%w[Solde])
  end

  it "combine les filtres avec la recherche" do
    get stays_path(q: "Client", status: "pending")
    expect(noms_affiches).to eq(%w[Attente])
  end

  it "reporte les filtres dans la navigation par trimestre" do
    get stays_path(status: "confirmed", solde: "1")
    expect(inertia.props[:period]["quarters"].first["href"]).to include("solde=1&status=confirmed&year=#{trimestre.year}")
  end

  # Un trimestre qui n'a de séjours que hors filtre s'éteint.
  it "compte les trimestres selon les filtres" do
    autre = trimestre.month == 1 ? 2 : 1
    create_stay(last: "Autre", status: "confirmed", total_cents: 5_000,
                arrival: Date.new(trimestre.year, (autre - 1) * 3 + 1, 10))

    get stays_path(status: "confirmed")
    expect(trimestre_compte(autre)).to eq([1, false])

    get stays_path(status: "pending")
    expect(trimestre_compte(autre)).to eq([0, true])

    get stays_path(status: "all", solde: "1")
    expect(trimestre_compte(autre)).to eq([1, false])
  end

  it "dit quand aucun séjour ne correspond aux filtres" do
    get stays_path(status: "pre_confirmed", solde: "1", year: trimestre.year - 5, quarter: 1)
    expect(inertia.props).to include(stays: [], filtered: true)
  end

  # Recherche par NUMÉRO de séjour (Michael, 2026-10-19) : « 718 » ramène le
  # séjour 718 seul, même hors des filtres affichés et d'un autre trimestre.
  describe "recherche par numéro de séjour" do
    it "ramène ce séjour seul, quels que soient le statut et le solde filtrés" do
      ancien = create_stay(last: "Ancien", status: "canceled", total_cents: 9_000,
                           arrival: trimestre.prev_year)

      get stays_path(q: ancien.id.to_s, status: "confirmed", solde: "1")

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:stays].map { |stay| stay["name"] }).to eq(["Client Ancien"])
      expect(inertia.props[:number]).to eq(ancien.id)
    end

    it "accepte le numéro précédé de #" do
      get stays_path(q: "##{paye.id}", status: "pending")
      expect(noms_affiches).to eq(%w[Paye])
    end

    it "retombe sur la recherche texte quand aucun séjour ne porte ce numéro" do
      get stays_path(q: (Stay.maximum(:id) + 1000).to_s, status: "all")
      expect(inertia.props).to include(stays: [], number: nil)
    end
  end
end
