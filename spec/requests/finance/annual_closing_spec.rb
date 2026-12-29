require "rails_helper"
require "zip"
require Rails.root.join("spec/support/finance_builders")

# Clôture d'exercice, comptes annuels au schéma BNB, immobilisations et export
# pour le comptable (revue expert-comptable du 2026-10-20).
RSpec.describe "Finances > Clôture et états annuels", type: :request do
  include FinanceBuilders

  let(:user) { User.create!(email: "compta-cloture@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year_2025) { build_fiscal_year(entity, year: 2025) }
  let!(:bank) { build_general_account(code: "550000", name: "Banque", klass: 5, nature: "asset") }
  let!(:sales) { build_general_account(code: "700000", name: "Ventes", klass: 7, nature: "revenue") }
  let!(:rent) { build_general_account(code: "613000", name: "Loyers", klass: 6, nature: "expense") }
  let!(:furniture) { build_general_account(code: "240000", name: "Mobilier", klass: 2) }
  let!(:depreciation) { build_general_account(code: "240001", name: "Amortissements mobilier", klass: 2) }
  let!(:dotation) { build_general_account(code: "630100", name: "Dotations aux amortissements", klass: 6, nature: "expense") }

  before do
    sign_in user
    post_simple_entry(entity: entity, debit_account: bank, credit_account: sales, amount_cents: 500_000, entry_date: Date.new(2025, 3, 1))
    post_simple_entry(entity: entity, debit_account: rent, credit_account: bank, amount_cents: 200_000, entry_date: Date.new(2025, 4, 1))
  end

  describe "la clôture" do
    it "montre l'aperçu : résultat, affectation et à-nouveau" do
      get closing_finance_fiscal_year_path(year_2025)

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/fiscal_years/closing")
      expect(inertia.props).to include(resultCents: 300_000, opening: "generate", blockers: [], openingDebitCents: 300_000, openingCreditCents: 300_000)
      expect(inertia.props[:appropriation]).to contain_exactly(include("code" => "693000", "debitCents" => 300_000), include("code" => "140000", "creditCents" => 300_000))
      expect(inertia.props[:openingLines]).to include(include("code" => "550000", "cents" => 300_000))
      expect(inertia.props[:urls]["close"]).to eq(close_finance_fiscal_year_path(year_2025))
    end

    it "ne propose pas de clôturer dans le désordre, et dit pourquoi" do
      get closing_finance_fiscal_year_path(build_fiscal_year(entity, year: 2026), opening: "none")

      expect(inertia.props[:blockers]).to include(a_string_including("Clôture d'abord l'exercice 2025"))
      expect(inertia.props[:urls]["close"]).to be_nil
      expect(inertia.props).to include(opening: "none", openingLines: [], openingCount: 0)
    end

    it "clôture, pose l'à-nouveau, puis rouvre avec un motif" do
      post close_finance_fiscal_year_path(year_2025), params: { opening: "generate" }

      expect(response).to redirect_to(finance_fiscal_years_path)
      expect(year_2025.reload).to be_closed
      year_2026 = entity.fiscal_years.reload.find { |year| year.starts_on.year == 2026 }
      expect(Accounting::Balances.opening?(year_2026)).to be(true)

      follow_redirect!
      row = inertia.props[:years].find { |year| year["id"] == year_2025.id }
      expect(row).to include("closed" => true)
      expect(row["urls"]).to include("reopen" => reopen_finance_fiscal_year_path(year_2025), "closing" => nil, "edit" => nil, "destroy" => nil)

      post reopen_finance_fiscal_year_path(year_2025), params: { reason: "Correction d'une facture oubliée" }
      expect(response).to redirect_to(finance_fiscal_years_path)
      expect(year_2025.reload).not_to be_closed
      expect(Accounting::Balances.opening?(year_2026)).to be(false)
    end

    it "refuse de rouvrir sans motif" do
      Accounting::CloseFiscalYear.new(fiscal_year: year_2025, opening: "none").run!

      post reopen_finance_fiscal_year_path(year_2025), params: { reason: "" }
      expect(year_2025.reload).to be_closed
      expect(flash[:alert]).to be_present
    end

    it "crée un exercice, et dit ce qui le bloque" do
      post finance_fiscal_years_path, params: { fiscal_year: { legal_entity_id: entity.id, starts_on: "2025-06-01", ends_on: "2026-05-31" } }

      expect(response).to redirect_to(new_finance_fiscal_year_path)
      follow_redirect!
      expect_inertia.to render_component("finance/fiscal_years/new")
      expect(inertia.props[:errors]["base"]).to include("chevauche")

      post finance_fiscal_years_path, params: { fiscal_year: { legal_entity_id: entity.id, starts_on: "2027-01-01", ends_on: "2027-12-31" } }
      expect(response).to redirect_to(finance_fiscal_years_path)
      expect(entity.fiscal_years.reload.map(&:label)).to include("2027")

      get edit_finance_fiscal_year_path(year_2025)
      expect(inertia.props[:year]).to eq("legalEntityId" => entity.id.to_s, "startsOn" => "2025-01-01", "endsOn" => "2025-12-31")
    end

    it "ne clôture plus par le formulaire de l'exercice" do
      patch finance_fiscal_year_path(year_2025), params: { fiscal_year: { status: "closed" } }
      expect(year_2025.reload).not_to be_closed
    end
  end

  describe "les comptes annuels" do
    it "affiche le bilan et le compte de résultats au schéma BNB" do
      get finance_annual_accounts_path(fiscal_year_id: year_2025.id)

      expect(response).to have_http_status(:ok)
      accounts = inertia.props[:accounts]
      expect(accounts["showAccounts"]).to be(false)
      expect(accounts).to include("balanced" => true, "assetsCents" => 300_000, "liabilitiesCents" => 300_000, "resultCents" => 300_000)
      expect(accounts["statements"]["assets"]["rows"].find { |row| row["code"] == "54/58" }).to include("cents" => 300_000)
      expect(accounts["statements"]["income"]["rows"].find { |row| row["code"] == "9904" }).to include("cents" => 300_000, "kind" => "total")
    end

    it "déplie les comptes de chaque rubrique à la demande" do
      get finance_annual_accounts_path(fiscal_year_id: year_2025.id, detail: "1")

      expect(inertia.props[:accounts]["showAccounts"]).to be(true)
      cash = inertia.props[:accounts]["statements"]["assets"]["rows"].find { |row| row["code"] == "54/58" }
      expect(cash["accounts"]).to contain_exactly(include("code" => "550000", "cents" => 300_000))
    end

    it "s'exporte en CSV, rubrique par rubrique" do
      get finance_annual_accounts_path(fiscal_year_id: year_2025.id, format: :csv)

      expect(response.media_type).to eq("text/csv")
      expect(response.body).to include("Code BNB", "Total de l'actif", "3000,00")
    end
  end

  describe "les immobilisations" do
    let(:asset_params) do
      { legal_entity_id: entity.id, name: "Poêle de masse", general_account_id: furniture.id,
        depreciation_account_id: depreciation.id, expense_account_id: dotation.id, acquired_on: "2025-09-15",
        acquisition: "1 200", useful_life_years: 5, prior_depreciation: "" }
    end

    it "inscrit un bien, passe sa dotation puis l'annule" do
      post finance_fixed_assets_path, params: { fixed_asset: asset_params }
      asset = FixedAsset.last
      expect(asset).to have_attributes(acquisition_cents: 120_000, prior_depreciation_cents: 0)

      get finance_fixed_assets_path(legal_entity_id: entity.id, fiscal_year_id: year_2025.id)
      expect_inertia.to render_component("finance/fixed_assets/index")
      expect(inertia.props[:year]).to include("label" => "2025", "closed" => false, "due" => { "count" => 1, "cents" => 8_000, "catchUps" => 0 })
      expect(inertia.props[:assets]).to contain_exactly(include("name" => "Poêle de masse", "dueCents" => 8_000, "doneCents" => nil, "netCents" => 120_000))
      # Le bien est au registre, pas encore au grand livre.
      expect(inertia.props[:ledgerCheck]).to include(include("code" => "240000", "registryCents" => 120_000, "ledgerCents" => 0))

      post depreciate_finance_fixed_assets_path, params: { fiscal_year_id: year_2025.id }
      expect(asset.reload.depreciations.sum(:amount_cents)).to eq(8_000)

      get finance_fixed_assets_path(legal_entity_id: entity.id, fiscal_year_id: year_2025.id)
      expect(inertia.props[:assets].first).to include("doneCents" => 8_000, "dueCents" => 0, "cancelUrl" => finance_cancel_fixed_asset_depreciation_path(asset.depreciations.first))
      get edit_finance_fixed_asset_path(asset)
      expect(inertia.props[:urls]["destroy"]).to be_nil

      delete finance_fixed_asset_path(asset)
      expect(FixedAsset.exists?(asset.id)).to be(true)

      post finance_cancel_fixed_asset_depreciation_path(asset.depreciations.first)
      expect(asset.reload.depreciations).to be_empty
    end

    it "refuse un bien sans valeur" do
      post finance_fixed_assets_path, params: { fixed_asset: asset_params.merge(acquisition: "") }

      expect(FixedAsset.count).to eq(0)
      expect(response).to redirect_to(new_finance_fixed_asset_path(legal_entity_id: entity.id))
      follow_redirect!
      expect(inertia.props[:errors]).to have_key("acquisitionCents")
    end

    it "corrige un bien" do
      asset = FixedAsset.create!(asset_params.except(:acquisition, :prior_depreciation).merge(acquisition_cents: 120_000))

      get edit_finance_fixed_asset_path(asset)
      expect_inertia.to render_component("finance/fixed_assets/edit")
      expect(inertia.props[:asset]).to include("name" => "Poêle de masse", "acquisitionCents" => 120_000, "usefulLifeYears" => "5")
      expect(inertia.props[:urls]["destroy"]).to eq(finance_fixed_asset_path(asset))

      patch finance_fixed_asset_path(asset), params: { fixed_asset: { useful_life_years: 10 } }
      expect(asset.reload.useful_life_years).to eq(10)
    end
  end

  describe "l'export pour le comptable" do
    it "livre un ZIP de CSV" do
      get finance_accountant_export_path(fiscal_year_id: year_2025.id)
      expect(inertia.props).to include(yearId: year_2025.id.to_s, downloadUrl: finance_download_accountant_export_path)

      get finance_download_accountant_export_path(fiscal_year_id: year_2025.id)
      expect(response.media_type).to eq("application/zip")

      names = []
      Zip::InputStream.open(StringIO.new(response.body)) do |zip|
        while (entry = zip.get_next_entry)
          names << entry.name
          expect(zip.read).to include("5000,00") if entry.name == "journaux.csv"
        end
      end
      expect(names).to contain_exactly("LISEZMOI.txt", "journaux.csv", "grand-livre.csv", "balance.csv",
                                       "balance-tiers.csv", "comptes-annuels.csv", "immobilisations.csv")
    end
  end
end
