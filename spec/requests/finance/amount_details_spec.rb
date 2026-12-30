require "rails_helper"
require Rails.root.join("spec/support/books_scenario")
require Rails.root.join("spec/support/amount_detail_helpers")

# Derrière chaque montant de la Comptabilité, ce qui le compose (demande de
# Gaëlle, 2026-12-29) : le total du détail EST le montant de l'écran.
RSpec.describe "Comptabilité > Détail d'un montant", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers
  include BooksScenario
  include AmountDetailHelpers

  let(:user) { User.create!(email: "gaelle@les4sources.be", password: "password123") }

  before do
    travel_to Time.zone.parse("2026-12-22 10:00")
    build_books
    sign_in user
  end

  def props_of(path)
    get path
    expect(response).to have_http_status(:ok)
    inertia.props.deep_stringify_keys
  end

  def column(url, name) = "#{url}&colonne=#{name}"

  it "ouvre chaque colonne de la balance, pour une structure ou pour toutes" do
    [{ legal_entity_id: foundation.id }, { legal_entity_id: foundation.id, from: "2026-04-01", to: "2026-12-31" }, {}].each do |filters|
      rows = props_of(finance_trial_balance_path(filters))["rows"]
      expect(rows.size).to be > 5
      rows.each do |row|
        { "report" => "openingCents", "debit" => "debitCents", "credit" => "creditCents", "solde" => "closingCents" }.each do |name, key|
          expect_detail(column(row["detail"], name), row[key])
        end
      end
    end
  end

  it "ouvre le report et le solde du grand livre, un tiers à la fois aussi" do
    [{}, { third_party_id: fournisseur.id }, { third_party_id: "none" }].each do |filters|
      account = props_of(finance_ledger_path(general_account_id: accounts[:fournisseurs].id, legal_entity_id: foundation.id, from: "2026-03-10", to: "2026-12-31", **filters))["account"]
      expect_detail(column(account["detail"], "report"), account["openingCents"])
      expect_detail(column(account["detail"], "solde"), account["closingCents"])
    end
  end

  it "ouvre la balance tiers, chaque structure depuis le début de son exercice" do
    %w[suppliers customers].each do |side|
      page = props_of(finance_third_party_balance_path(side: side))
      rows = page["rows"]
      expect(rows).to be_present
      rows.each do |row|
        expect_detail(column(row["detail"], "report"), row["openingCents"])
        expect_detail(column(row["detail"], "debit"), row["debitCents"])
        expect_detail(column(row["detail"], "credit"), row["creditCents"])
        expect_detail(column(row["detail"], "solde"), row["dueCents"])
      end
      expect_detail(column(page["unassigned"]["detail"], "solde"), page["unassigned"]["dueCents"]) if page["unassigned"]
    end
  end

  it "ouvre les pôles et le contrôle croisé" do
    page = props_of(finance_analytic_balance_path(from: "2026-01-01", to: "2026-12-31"))
    (page["rows"] + [page["unallocated"]].compact).each do |row|
      expect_detail(row["details"]["revenue"], row["revenueCents"])
      expect_detail(row["details"]["charges"], row["chargesCents"])
      expect_detail(row["details"]["net"], row["netCents"])
    end

    page = props_of(finance_cross_check_path(from: "2026-12-01", to: "2026-12-31", month: "2026-12"))
    details = page["details"]
    expect_detail(details["journal"], page["journalCents"])
    expect_detail(details["stays"], page["stays"]["cents"])
    expect_detail(details["cashed"], page["cashedCents"])
    expect_detail(details["pending"], page["pending"]["cents"])
    page["rows"].each { |row| expect_detail(row["detail"], row["revenueCents"]) }
  end

  it "ouvre les comptes annuels, un exercice ouvert et son précédent clôturé" do
    [year_2026, year_2025].each do |year|
      statements = props_of(finance_annual_accounts_path(fiscal_year_id: year.id))["accounts"]["statements"]
      statements.values.flat_map { |statement| statement["rows"] }.each do |row|
        lines = [row, *row["accounts"]].select { |line| line["details"] }
        lines.each do |line|
          expect_detail(line["details"]["now"], line["cents"].to_i)
          expect_detail(line["details"]["previous"], line["previousCents"].to_i)
        end
      end
    end
  end

  it "ouvre les comptes approuvés jusqu'aux écritures, écart compris" do
    booked = Accounting::Balances.new(foundation).through(year_2025.ends_on)
    balances = GeneralAccount.where(id: booked.keys).reject(&:appropriation?).to_h { |account| [account, booked[account.id] + (account.klass == 7 ? -12_345 : 0)] }
    balances[GeneralAccount.create!(code: "741234", name: "Subside oublié")] = -5_000
    Accounting::RecordApprovedStatement.new(fiscal_year: year_2025, balances: balances, source: "Winbooks").run!

    [[year_2025, {}], [year_2025, { lecture: "grand_livre" }], [year_2026, {}]].each do |year, reading|
      page = props_of(finance_annual_accounts_path(fiscal_year_id: year.id, **reading))["accounts"]
      page["statements"].values.flat_map { |statement| statement["rows"] }.flat_map { |row| [row, *row["accounts"]] }.select { |line| line["details"] }.each do |line|
        expect_detail(line["details"]["now"], line["cents"].to_i)
        expect_detail(line["details"]["previous"], line["previousCents"].to_i)
      end
      expect(page["previousApproved"]).to be(year == year_2026)
      next expect(page["approval"]).to(be_nil) if year == year_2026

      approval = page["approval"]
      expect(approval).to include("reading" => reading.empty?, "source" => "Winbooks")
      expect(approval["income"].map { |row| row["code"] }).to include("741234")
      expect(approval["income"].sum { |row| row["gapCents"] }).to eq(approval["resultGapCents"])
      expect_detail(approval["ledgerResultDetail"], approval["ledgerResultCents"])
      approval["income"].each { |row| %w[approved ledger gap].each { |part| expect_detail(row["details"][part], row["#{part}Cents"]) } }
    end
  end

  it "ouvre la TVA : trimestres, grilles, comptes et listing" do
    page = props_of(finance_vat_returns_path(year: 2026))
    page["quarters"].each do |quarter|
      %w[due deductible balance].each { |part| expect_detail(quarter["details"][part], quarter["#{part}Cents"]) }
    end
    expect_detail(page["accounts"]["details"]["owed"], page["accounts"]["owedCents"])
    expect_detail(page["accounts"]["details"]["paid"], page["accounts"]["paidCents"])

    page = props_of(finance_vat_return_path("2026-T4"))
    page["sections"].flat_map { |section| section["rows"] }.each { |row| expect_detail(row["detail"], row["cents"]) }
    without = page["withoutDocument"]
    expect(without).to include("purchasesCents" => 4_000, "salesCents" => 3_000)
    expect_detail(without["details"]["purchases"], without["purchasesCents"])
    expect_detail(without["details"]["sales"], without["salesCents"])

    rows = props_of(finance_vat_listing_path(year: 2026))["rows"]
    expect(rows).to be_present
    rows.each do |row|
      expect_detail(row["details"]["base"], row["baseCents"])
      expect_detail(row["details"]["vat"], row["vatCents"])
    end
  end

  it "ouvre le coût d'encaissement et les catégories Stripe à ranger" do
    page = props_of(finance_collection_cost_path(from: "2026-01-01", to: "2026-12-31"))
    expect_detail(page["transferDetail"], page["transferCents"])
    row = page["rows"].sole
    { "gross" => 260_000, "fees" => 6_800, "net" => 253_200 }.each do |part, cents|
      expect(row["#{part}Cents"]).to eq(cents)
      expect_detail(row["details"][part], cents)
    end
    month = page["feeMonths"].sole
    expect_detail(month["detail"], month["countedCents"])

    uncovered = props_of(finance_stripe_path)["accounts"].flat_map { |account| account["uncovered"] }
    uncovered.each { |item| expect_detail(item["detail"], item["grossCents"]) }
  end

  it "ouvre les immobilisations, la clôture et le budget" do
    page = props_of(finance_fixed_assets_path(legal_entity_id: foundation.id))
    page["assets"].each { |asset| expect_detail(asset["depreciated"], asset["depreciatedCents"]) }
    page["ledgerCheck"].each do |check|
      expect_detail(check["detail"], check["ledgerCents"])
      expect(check["shares"].sum { |share| share["cents"] }).to eq(check["registryCents"])
    end

    page = props_of(closing_finance_fiscal_year_path(year_2026, opening: "generate"))
    expect_detail(page["resultDetail"], page["resultCents"])
    expect(page["openingLines"].map { |line| line["code"] }).to include("140000", "440000")
    page["openingLines"].each { |line| expect_detail(line["detail"], line["cents"].abs) }
    page["appropriation"].each { |line| expect_detail(line["detail"], [line["debitCents"], line["creditCents"]].max) }

    [2026, 2027].each do |year|
      page = props_of(finance_budget_path(entity_id: foundation.id, year: year))
      rows = page["groups"].flat_map { |group| group["rows"] }
      expect(rows).to be_present
      rows.each { |row| expect_detail(row["detail"], row["referenceCents"]) }
      expect_detail(page["pending"]["detail"], page["pending"]["cents"])
    end
  end

  it "ouvre la trésorerie jusqu'aux lignes de banque et aux séjours" do
    treasury = props_of(finance_treasury_path)["treasury"]
    summary = treasury["summary"]
    %w[balance incoming late outgoing lowest].each { |part| expect_detail(summary["details"][part], summary["#{part}Cents"]) }
    expect(summary["lowestCents"]).to be < summary["balanceCents"]
    treasury["accounts"].each { |account| expect_detail(account["detail"], account["balanceCents"]) }
    liabilities = treasury["warnings"]["liabilities"]
    expect_detail(liabilities["retained"], liabilities["retainedCents"])
  end

  it "ouvre le rapprochement bancaire, avant et après le relevé" do
    %w[2026-12-05 2026-12-31].each do |date|
      props_of(finance_bank_reconciliation_path(legal_entity_id: foundation.id, date: date))["rows"].each do |row|
        details = row["details"]
        expect_detail({ "title" => "Banque", "rows" => details["bank"] }, row["bankCents"])
        expect_detail(details["ledger"], row["ledgerCents"])
        expect_detail(details["yearLines"], row["bankCents"] - row["bankStartCents"])
        expect_detail(details["unposted"], row["unpostedCents"])
        expect_detail(details["opening"], row["openingCents"])
        expect(details["mismatches"].sum { |line| line["cents"] }).to eq(row["mismatchCents"])
      end
    end
  end

  it "ouvre la caisse, ses comptages, un relevé importé et le dépôt-vente" do
    totals = props_of(finance_cash_sheet_path(month: "2026-12"))["sheet"]["totals"]
    expect_detail(totals["openingDetail"], totals["openingCents"])

    count = props_of(finance_cash_counts_path)["counts"].sole
    expect_detail(count["expectedDetail"], count["expectedCents"])
    form = props_of(new_finance_cash_count_path)
    expect_detail(form["expectedDetail"], form["expectedCents"])

    row = props_of(finance_coda_import_path(statement.coda_import))["statements"].sole
    expect_detail(row["detail"], row["newBalanceCents"] - row["oldBalanceCents"])

    year = props_of(yearly_finance_consignment_reports_path(year: 2026))["rows"].sole
    %w[grossCents commissionCents netCents].each { |key| expect(year["months"].sum { |month| month[key] }).to eq(year[key]) }
  end

  it "range une longue liste par mois, puis descend jusqu'à l'écriture" do
    stub_const("Bookkeeping::Details::Base::LONG_LIST", 5)
    path = finance_amount_detail_path("ecritures", comptes: accounts[:bar].id, structures: foundation.id, du: "2026-01-01", au: "2026-12-31", sens: "credit")
    detail = detail_of(path)
    expect(detail["title"]).to eq("700300 Bar")
    expect(detail["link"]).to include("label" => "Ouvrir le grand livre")
    expect(detail["rows"].first).to include("label" => "Janvier 2026")

    line = detail_of(detail["rows"].first["detail"])["rows"].first
    expect(line).to include("label" => "Recette du bar", "dateLabel" => "02/01/2026", "cents" => 1_000)
    get finance_amount_detail_entry_path(line["entryId"]), headers: { "Accept" => "application/json" }
    expect(JSON.parse(response.body)["entry"]).to include("id" => line["entryId"], "label" => "Recette du bar")
  end

  it "ne connaît que ses sortes de détail, et des dates lisibles" do
    [finance_amount_detail_path("mystere"), finance_amount_detail_path("ecritures", du: "hier", au: "2026-12-31")].each do |path|
      sign_in user
      expect { get path }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])

    get finance_amount_detail_path("sejours", du: "2026-12-01", au: "2026-12-31")
    expect(response).to redirect_to(root_path)
  end
end
