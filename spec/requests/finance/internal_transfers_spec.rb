require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Banque › Virements internes (demande de Gaëlle, 2026-12-29).
RSpec.describe "Comptabilité > Virements internes", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "virements@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:virements) { build_general_account(code: "580000", name: "Virements internes") }
  let!(:caisse) { build_cash_account(entity, build_general_account(code: "570000", name: "Caisse"), name: "Caisse", kind: "cash") }
  let!(:triodos) { build_cash_account(entity, build_general_account(code: "550000", name: "Triodos"), name: "Triodos") }

  def mouvement(compte, cents, on, label)
    entry = build_cash_entry(compte, amount_cents: cents, entry_date: on, label: label)
    allocate(entry, account: virements, amount_cents: cents, entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry).run!
  end

  def screen(**params)
    get finance_internal_transfers_path(params)
    expect_inertia.to render_component("finance/internal_transfers/index")
    inertia.props[:screen]
  end

  before do
    travel_to Time.zone.parse("2026-12-30 10:00")
    sign_in user
    Human.create!(name: "Camille", email: "camille@example.com")
    mouvement(caisse, -10_000, Date.new(2026, 2, 1), "Cash Camille")
    mouvement(triodos, 4_000, Date.new(2026, 8, 1), "Remboursement caisse")
  end

  it "dit qui n'a pas rendu, et chaque montant s'ouvre" do
    props = screen
    row = props["cashRows"].sole

    expect(row).to include("title" => "Cash Camille", "who" => "Camille", "cents" => 10_000, "state" => "Sorti de la caisse, pas revenu")
    expect(props["otherRows"].sole).to include("cents" => -4_000, "state" => "Reçu en banque, départ pas trouvé")
    expect(props["balance"]["cents"]).to eq(6_000)
    expect(props["totals"].values.sum { |total| total["cents"] }).to eq(6_000)
    expect(row["detail"]["rows"].sum { |line| line["cents"] }).to eq(10_000)

    get props["balance"]["detail"]
    expect(response.parsed_body["detail"]["rows"].sum { |line| line["cents"] }).to eq(6_000)
  end

  it "pointe deux lignes ensemble, montre le reste, puis défait" do
    props = screen
    post finance_letterings_path, params: { line_ids: (props["cashRows"] + props["otherRows"]).flat_map { |row| row["lineIds"] } }

    row = screen["cashRows"].sole
    expect(row).to include("cents" => 6_000, "initialCents" => 10_000, "how" => "Pointé à la main")
    delete row["lettering"]["destroyUrl"]
    expect(screen["cashRows"].sole["cents"]).to eq(10_000)
  end

  it "se lit à une date, et la clôture y mène" do
    expect(screen(date: "2026-06-30")["balance"]["cents"]).to eq(10_000)

    get closing_finance_fiscal_year_path(year)
    expect(inertia.props[:urls]["internalTransfers"]).to eq(finance_internal_transfers_path(legal_entity_id: entity.id, date: "2026-12-31"))
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])
    get finance_internal_transfers_path

    expect(response).to redirect_to(root_path)
  end
end
