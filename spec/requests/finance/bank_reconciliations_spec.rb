require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Banque › Rapprochement bancaire (Michael, 2026-12-22).
RSpec.describe "Comptabilité > Rapprochement bancaire", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "rapprochement@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:banque) { build_general_account(code: "550000", name: "Triodos") }
  let!(:fonds) { build_general_account(code: "140000", name: "Résultat reporté", klass: 1, nature: "liability") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Fondation — Triodos") }

  before do
    travel_to Time.zone.parse("2026-12-22 10:00")
    sign_in user
    post_simple_entry(entity: entity, debit_account: banque, credit_account: fonds, amount_cents: 500_000,
                      entry_date: Date.new(2026, 1, 1), journal: "opening", label: "À-nouveau")
    import = CodaImport.create!(filename: "releve.cod", sha256: SecureRandom.hex(32), content: "x")
    CodaStatement.create!(coda_import: import, cash_account: triodos, sequence_number: "000", period_year: 2026,
                          old_balance_cents: 0, new_balance_cents: 504_000, new_balance_date: Date.new(2026, 12, 17))
    build_cash_entry(triodos, amount_cents: 4_000, entry_date: Date.new(2026, 12, 10))
  end

  it "rapproche chaque compte de la structure à la date choisie" do
    get finance_bank_reconciliation_path(legal_entity_id: entity.id, date: "2026-12-31")

    expect_inertia.to render_component("finance/bank_reconciliations/show")
    expect(inertia.props[:dateLabel]).to eq("31 décembre 2026")
    row = inertia.props[:rows].sole
    expect(row).to include("code" => "550000", "bankCents" => 504_000, "ledgerCents" => 500_000, "differenceCents" => 4_000,
                           "unpostedCount" => 1, "reconciled" => false)
    expect(row["anchor"]).to include("dateLabel" => "17 décembre 2026", "covered" => false)
    expect(inertia.props[:guide]["terms"].map { |t| t["word"] }).to include("Rapprochement bancaire")
    expect(inertia.props[:quickDates].map { |d| d["label"] }).to include("31 décembre 2026", "Aujourd'hui")
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])

    get finance_bank_reconciliation_path

    expect(response).to redirect_to(root_path)
  end
end
