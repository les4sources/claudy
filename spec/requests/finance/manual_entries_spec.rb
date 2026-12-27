require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Opérations diverses (Michael, 2026-12-22) : l'écran React des
# écritures tapées à la main, leur extourne et leur contre-passation.
RSpec.describe "Comptabilité > Opérations diverses", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "od-ecran@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year_2026) { build_fiscal_year(entity, year: 2026) }
  let!(:year_2027) { build_fiscal_year(entity, year: 2027) }
  let(:accrued) { build_general_account(code: "491000", name: "Produits acquis", klass: 4, nature: "asset") }
  let(:revenue) { build_general_account(code: "700000", name: "Locations", klass: 7, nature: "revenue") }
  let(:bank) { build_general_account(code: "550000", name: "Banque") }

  before do
    travel_to Time.zone.parse("2026-12-22 10:00")
    sign_in user
  end

  def payload(cents: 150_000, reason: "Subside 2026 versé en 2027")
    { manual_entry: {
      legal_entity_id: entity.id, entry_date: "2026-12-31", label: "Produits acquis 2026", reason: reason,
      lines: [{ account_id: accrued.id, debit_cents: cents }, { account_id: revenue.id, credit_cents: 150_000 }]
    } }
  end

  def od!
    Accounting::PostManualEntry.new(legal_entity: entity, entry_date: Date.new(2026, 12, 31), label: "Produits acquis 2026",
                                    reason: "Subside", user: user,
                                    lines: [{ account_id: accrued.id, debit_cents: 150_000 }, { account_id: revenue.id, credit_cents: 150_000 }]).run!
  end

  it "liste les opérations, avec leur état, et l'aide de l'écran" do
    od!

    get finance_manual_entries_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("finance/manual_entries/index")
    row = inertia.props[:entries].first
    expect(row).to include("reference" => "Opérations diverses 2026/1", "label" => "Produits acquis 2026", "totalCents" => 150_000)
    expect(inertia.props[:guide]["purpose"]).to include("opérations diverses")
    expect(inertia.props[:guide]["terms"].map { |t| t["word"] }).to include("Extourne")
  end

  it "propose les comptes sans ceux de trésorerie reliés à une banque" do
    build_cash_account(entity, bank)
    accrued && revenue

    get new_finance_manual_entry_path

    expect_inertia.to render_component("finance/manual_entries/new")
    codes = inertia.props[:options]["accounts"].map { |o| o["label"].split.first }
    expect(codes).to include("491000", "700000")
    expect(codes).not_to include("550000")
    expect(inertia.props[:defaults]["lines"].size).to eq(2)
  end

  it "préremplit l'extourne des régularisations de l'à-nouveau, en miroir" do
    Accounting::PostDocument.new(legal_entity: entity, journal: "opening", entry_date: Date.new(2026, 1, 1), label: "À-nouveau",
                                 lines: [{ account: accrued, debit_cents: 85_000 }, { account: bank, credit_cents: 85_000 }]).run!

    get new_finance_manual_entry_path(legal_entity_id: entity.id)
    expect(inertia.props[:regularisationsUrl]).to include("prefill=regularisations")

    get new_finance_manual_entry_path(legal_entity_id: entity.id, prefill: "regularisations")

    expect(inertia.props[:prefilled]).to be(true)
    defaults = inertia.props[:defaults]
    expect(defaults["entryDate"]).to eq("2026-01-01")
    expect(defaults["lines"].first).to include("accountId" => accrued.id.to_s, "creditCents" => 85_000, "debitCents" => nil)
    expect(defaults["lines"].size).to eq(2)
  end

  it "passe l'opération et mène à sa fiche" do
    expect { post finance_manual_entries_path, params: payload }.to change(ManualEntry, :count).by(1)

    od = ManualEntry.last
    expect(response).to redirect_to(finance_manual_entry_path(od))
    expect(flash[:notice]).to include("Opérations diverses 2026/1")
    expect(od.journal_entry.journal_lines.sum(:debit_cents)).to eq(150_000)
  end

  it "joint la pièce envoyée avec le formulaire" do
    piece = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4 calcul"), "application/pdf", original_filename: "calcul.pdf")
    params = payload
    params[:manual_entry][:piece] = piece

    post finance_manual_entries_path, params: params

    expect(ManualEntry.last.piece).to be_attached
  end

  it "renvoie les refus champ par champ, sans rien écrire" do
    post finance_manual_entries_path, params: payload(cents: 100_000, reason: "")

    expect(ManualEntry.count).to eq(0)
    follow_redirect!
    errors = inertia.props[:errors]
    expect(errors.keys).to include("manualEntry.reason", "manualEntry.lines")
  end

  it "montre la fiche, puis extourne au 1er janvier suivant" do
    od = od!

    get finance_manual_entry_path(od)
    expect_inertia.to render_component("finance/manual_entries/show")
    expect(inertia.props[:canExtourne]).to be(true)
    expect(inertia.props[:extourneDateLabel]).to eq("1er janvier 2027")
    expect(inertia.props[:entry]["lines"].map { |l| l["accountCode"] }).to contain_exactly("491000", "700000")

    post extourne_finance_manual_entry_path(od)

    extourne = ManualEntry.find_by(extourne_of_id: od.journal_entry.id)
    expect(response).to redirect_to(finance_manual_entry_path(extourne))
    expect(extourne.entry_date).to eq(Date.new(2027, 1, 1))

    get finance_manual_entry_path(od)
    expect(inertia.props[:canExtourne]).to be(false)
    expect(inertia.props[:entry]["extourne"]["reference"]).to eq(extourne.reference)
  end

  it "contre-passe avec un motif, ou dit ce qui manque" do
    od = od!

    post reverse_finance_manual_entry_path(od), params: { reversal: { entry_date: "2026-12-31", reason: "" } }
    follow_redirect!
    expect(inertia.props[:errors]).to have_key("reversal.reason")

    post reverse_finance_manual_entry_path(od), params: { reversal: { entry_date: "2026-12-31", reason: "Mauvais compte" } }
    expect(od.reload).to be_reversed
  end

  it "mène du grand livre à la fiche de l'opération" do
    od = od!

    get finance_ledger_path(general_account_id: accrued.id, legal_entity_id: entity.id)

    expect(inertia.props[:account]["lines"].map { |line| line["url"] }).to include(finance_manual_entry_path(od))
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])

    get finance_manual_entries_path

    expect(response).to redirect_to(root_path)
  end
end
