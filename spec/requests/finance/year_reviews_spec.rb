require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# La revue de l'année : relire l'exercice compte par compte, corriger sur place,
# dire « tout est bon » (Michael, 2026-12-30, demande de Gaëlle).
RSpec.describe "Comptabilité > Revue de l'année", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "revue@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:attente) { build_general_account(code: "499000", name: "Attente", klass: 4) }
  let!(:buffets) { build_general_account(code: "601100", name: "Achats buffets", klass: 6, nature: "expense") }
  let!(:ventes) { build_general_account(code: "701001", name: "Bar", klass: 7, nature: "revenue") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Triodos") }
  let!(:interbio) { post_cash(attente, -4_500, "Virement 12", counterparty_name: "Épicerie Interbio") }
  let!(:recette) { post_cash(ventes, 2_000, "Bar de juin") }

  before { sign_in user }

  def post_cash(account, cents, label, **more)
    entry = build_cash_entry(triodos, amount_cents: cents, label: label)
    entry.update!(more) if more.any?
    allocate(entry, account: account, amount_cents: cents, entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry).run!
  end

  def review(**query)
    get finance_year_review_path(query)
    inertia.props[:review]
  end

  def codes(**query) = review(**query)["accounts"].map { |account| account["code"] }

  def lines_of(account, **query)
    get finance_year_review_account_path(account, fiscal_year_id: year.id, **query)
    JSON.parse(response.body)
  end

  def line_on(account) = JournalLine.find_by!(general_account: account)

  def approve(account, ids = JournalLine.where(general_account: account).ids)
    post finance_year_review_account_path(account, fiscal_year_id: year.id), params: { line_ids: ids }
  end

  it "montre chaque compte avec son solde, sans la banque" do
    props = review
    expect_inertia.to render_component("finance/year_reviews/show")
    expect(props["accounts"].map { |a| a.values_at("code", "count", "closingCents", "done") })
      .to eq([["499000", 1, 4_500, false], ["701001", 1, -2_000, false]])
    expect(props["progress"]).to eq("done" => 0, "total" => 2)
    expect(inertia.props[:guide]).to be_present
  end

  it "ouvre le même solde que son détail" do
    row = review["accounts"].first
    get row["detail"]
    expect(JSON.parse(response.body).dig("detail", "rows").sum { |r| r["cents"] }).to eq(4_500)
  end

  it "donne les lignes d'un compte, avec qui est derrière" do
    line = lines_of(attente)["lines"].sole
    expect(line).to include("label" => "Virement 12", "thirdParty" => "Épicerie Interbio", "debitCents" => 4_500,
                            "changeUrl" => finance_journal_line_path(line_on(attente)))
  end

  it "cache une écriture et sa contre-passation, et le dit" do
    Accounting::UnpostCashEntry.new(cash_entry: interbio.source).run!

    expect(codes).to eq(["701001"])
    expect(lines_of(attente)).to include("lines" => [], "cancelled" => a_hash_including("count" => 2))
  end

  it "montre une ligne à affecter, et l'affecte d'ici" do
    entry = build_cash_entry(triodos, amount_cents: -1_250, label: "Colruyt")
    build_cash_entry(triodos, amount_cents: -99, label: "L'an passé", entry_date: Date.new(2025, 12, 31))
    line = review["pending"].sole
    expect(line).to include("title" => "Colruyt", "remainingCents" => -1_250)

    post line.dig("form", "allocateUrl"), headers: { "Referer" => "http://www.example.com#{finance_year_review_path(q: 'col')}" },
                                          params: { cash_allocation: { general_account_id: buffets.id, legal_entity_id: line.dig("form", "entityId"), amount: "-12,50" } }
    expect(response).to redirect_to(finance_year_review_path(q: "col"))
    expect(entry.reload.status).to eq("allocated")
    expect(line_on(buffets).debit_cents).to eq(1_250)
  end

  it "dit sur place pourquoi une affectation est refusée" do
    entry = build_cash_entry(triodos, amount_cents: -1_250, label: "Colruyt")
    post finance_cash_entry_allocations_path(entry), headers: { "Referer" => "http://www.example.com#{finance_year_review_path}" },
                                                     params: { cash_allocation: { general_account_id: "", legal_entity_id: entity.id, amount: "-12,50" } }
    follow_redirect!
    expect(inertia.props[:errors].values.sole).to be_present
    expect(entry.reload.status).to eq("pending")
  end

  it "retient qu'un compte est relu, et signale ce qui y arrive ensuite" do
    approve(ventes)
    row = review["accounts"].last
    expect(row).to include("done" => true, "freshIds" => [], "reviewed" => a_string_including(user.email))
    expect(codes(etat: "a-relire")).to eq(["499000"])

    moved = line_on(attente)
    Accounting::ChangeLineAccount.new(line: moved, account: ventes, user: user).run!
    expect(review(etat: "a-relire")["accounts"].sole).to include("code" => "701001", "done" => false, "freshIds" => [moved.id])
  end

  it "ne retient que les lignes qu'on avait sous les yeux" do
    approve(ventes, [])
    expect(review["accounts"].last).to include("done" => false, "freshIds" => [line_on(ventes).id])

    delete finance_year_review_account_path(ventes, fiscal_year_id: year.id)
    expect(AccountReview.count).to eq(0)
  end

  it "cherche un nom, un compte ou un montant" do
    expect(codes(q: "epicerie")).to eq(["499000"])
    expect(codes(q: "7010")).to eq(["701001"])
    expect(codes(q: "45,00")).to eq(["499000"])
    expect(codes(q: "introuvable")).to eq([])
    expect(lines_of(attente, q: "bar")["lines"]).to eq([])
  end

  it "filtre par famille de comptes" do
    expect(codes(famille: "produits")).to eq(["701001"])
    expect(codes(famille: "bilan")).to eq(["499000"])
  end

  it "s'ouvre sur le plus ancien exercice encore ouvert" do
    build_fiscal_year(entity, year: 2025, status: "closed")
    build_fiscal_year(entity, year: 2027)
    expect(review.dig("year", "label")).to eq("2026")
    expect(review(fiscal_year_id: FiscalYear.find_by(starts_on: "2025-01-01").id)["year"]).to include("label" => "2025", "closed" => true)
  end

  it "ne mêle pas les structures" do
    autre = build_legal_entity(name: "SRL", form: "srl")
    get finance_year_review_path(legal_entity_id: autre.id)
    expect(inertia.props[:review]).to be_nil
  end

  it "reste fermée à qui n'a pas la Comptabilité" do
    user.update!(access_roles: ["kid"])
    approve(ventes)
    expect(AccountReview.count).to eq(0)
  end
end
