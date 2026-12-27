require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# L'export Excel du grand livre et de la balance (Michael, 2026-12-22).
RSpec.describe "Finances > Export du grand livre et de la balance", type: :request do
  include FinanceBuilders

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:srl) { build_legal_entity(name: "Domaine d'Ahinvaux SRL", form: "srl") }
  let!(:bank) { build_general_account(code: "550000", name: "Banque") }
  let!(:energie) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let(:annee) { { legal_entity_id: entity.id, from: "2026-01-01", to: "2026-12-31" } }

  before do
    sign_in user
    [entity, srl].each { |e| [2025, 2026].each { |year| build_fiscal_year(e, year: year) } }
    post_simple_entry(entity: entity, debit_account: energie, credit_account: bank, amount_cents: 7_000, entry_date: Date.new(2025, 5, 1))
    post_simple_entry(entity: entity, debit_account: energie, credit_account: bank, amount_cents: 10_000, entry_date: Date.new(2026, 3, 1), label: "Mars")
    post_simple_entry(entity: entity, debit_account: energie, credit_account: bank, amount_cents: 2_550, entry_date: Date.new(2026, 7, 1), label: "Juillet")
    post_simple_entry(entity: srl, debit_account: energie, credit_account: bank, amount_cents: 99_900, entry_date: Date.new(2026, 3, 1), label: "Chez la SRL")
  end

  # Les feuilles d'un classeur : nom => lignes de valeurs brutes.
  def feuilles
    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq(Finance::BooksPeriod::XLSX)
    zip = Zip::File.open_buffer(StringIO.new(response.body))
    noms = Nokogiri::XML(zip.read("xl/workbook.xml")).remove_namespaces!.xpath("//sheet").map { |s| s["name"] }
    noms.each_with_index.to_h do |nom, i|
      xml = Nokogiri::XML(zip.read("xl/worksheets/sheet#{i + 1}.xml")).remove_namespaces!
      [nom, xml.xpath("//row").map { |row| row.xpath("c").to_h { |c| [c["r"][/[A-Z]+/], c.at_xpath("v") ? c.text.to_f : c.text] } }]
    end
  end

  it "exporte la balance avec le report, une seule structure" do
    get finance_export_trial_balance_path(annee)

    expect(response.headers["Content-Disposition"]).to include("balance-fondation-les-4-sources-2026-01-01-2026-12-31.xlsx")
    banque, charges, total = feuilles.fetch("Balance").drop(1)
    expect(banque).to include("A" => "550000", "C" => -70.0, "D" => 0.0, "E" => 125.5, "G" => 195.5)
    expect(charges).to include("A" => "612000", "C" => 0.0, "D" => 125.5, "F" => 125.5)
    expect(total).to include("A" => "Total", "D" => 125.5, "E" => 125.5)
  end

  it "exporte tout le grand livre avec sa balance, solde qui court" do
    get finance_export_ledger_path(annee)

    classeur = feuilles
    expect(classeur.keys).to eq(["Grand livre", "Balance"])
    lignes = classeur["Grand livre"].drop(1)
    expect(lignes.map { |l| [l["A"], l["E"], l["J"]] }).to eq([
      ["550000", "Report", -70.0], ["550000", "Mars", -170.0], ["550000", "Juillet", -195.5], ["550000", "Total 550000", -195.5],
      ["612000", "Report", 0.0], ["612000", "Mars", 100.0], ["612000", "Juillet", 125.5], ["612000", "Total 612000", 125.5]
    ])
  end

  it "exporte un seul compte en cours d'année, avec le report de l'exercice" do
    get finance_export_ledger_path(annee.merge(from: "2026-07-01", general_account_id: energie.id))

    expect(response.headers["Content-Disposition"]).to include("grand-livre-612000-")
    classeur = feuilles
    expect(classeur.keys).to eq(["Grand livre"])
    expect(classeur["Grand livre"].drop(1).map { |l| l["J"] }).to eq([100.0, 125.5, 125.5])
  end

  it "garde le filtre par tiers de l'écran" do
    proximus = ThirdParty.create!(name: "Proximus", kind: "supplier")
    JournalLine.joins(:journal_entry).find_by!(journal_entries: { label: "Juillet" }, general_account_id: energie.id).update_columns(third_party_id: proximus.id)

    get finance_export_ledger_path(annee.merge(general_account_id: energie.id, third_party_id: proximus.id))
    expect(feuilles["Grand livre"].drop(1).map { |l| l["E"] }).to eq(["Report", "Juillet", "Total 612000"])

    get finance_export_ledger_path(annee.merge(general_account_id: energie.id, third_party_id: "none"))
    expect(feuilles["Grand livre"].drop(1).map { |l| l["E"] }).to eq(["Report", "Mars", "Total 612000"])
  end

  it "refuse sans structure, ou à cheval sur deux exercices" do
    get finance_export_trial_balance_path(from: "2026-01-01", to: "2026-12-31")
    expect(flash[:alert]).to include("Choisis une structure")

    get finance_export_ledger_path(annee.merge(from: "2025-07-01"))
    expect(flash[:alert]).to include("un seul exercice")

    get finance_trial_balance_path(annee.merge(from: "2025-07-01"))
    expect(inertia.props[:export]).to include("state" => "straddle", "links" => [])

    get finance_trial_balance_path(from: "2026-01-01", to: "2026-12-31")
    expect(inertia.props[:export]).to include("state" => "no_entity", "links" => [])
  end

  it "montre à l'écran le même solde que le grand livre" do
    get finance_trial_balance_path(annee)
    expect(inertia.props[:export]).to include("state" => "ready", "entityName" => "Fondation Les 4 Sources")
    expect(inertia.props[:export]["links"].map { |link| link["label"] }).to eq(["Exporter la balance"])
    expect(inertia.props[:balanced]).to be(true)
    expect(inertia.props[:totals]["openingCents"]).to eq(-7_000)
    banque = inertia.props[:rows].find { |row| row["code"] == "550000" }
    expect(banque).to include("openingCents" => -7_000, "closingCents" => -19_550)

    get finance_ledger_path(annee.merge(general_account_id: bank.id))
    expect(inertia.props[:export]["links"].map { |link| link["label"] }).to eq(["Exporter ce compte", "Exporter tout le grand livre"])
    expect(inertia.props[:account]).to include("openingCents" => -7_000, "closingCents" => -19_550)
  end
end
