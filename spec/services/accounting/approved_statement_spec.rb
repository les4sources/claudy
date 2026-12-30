require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les comptes approuvés d'un exercice, lus par les comptes annuels à la place
# du grand livre (Michael, 2026-12-30). Montants inventés.
RSpec.describe Accounting::RecordApprovedStatement do
  include FinanceBuilders

  let(:entity) { build_legal_entity }
  let!(:year) { build_fiscal_year(entity, year: 2024) }
  let(:bank) { build_general_account(code: "550000", name: "Banque") }
  let(:retained) { build_general_account(code: "149999", name: "Résultat de l'année", klass: 1, nature: "equity") }
  let(:rooms) { build_general_account(code: "700000", name: "Locations", klass: 7, nature: "revenue") }
  let(:grants) { build_general_account(code: "740003", name: "Subsides", klass: 7, nature: "revenue") }
  let(:rent) { build_general_account(code: "610100", name: "Loyers", klass: 6, nature: "expense") }
  let(:receivable) { build_general_account(code: "416000", name: "Subsides à recevoir", klass: 4) }

  before do
    post_simple_entry(entity: entity, debit_account: bank, credit_account: rooms, amount_cents: 40_000, entry_date: Date.new(2024, 6, 1))
    post_simple_entry(entity: entity, debit_account: rent, credit_account: bank, amount_cents: 70_000, entry_date: Date.new(2024, 7, 1))
    Accounting::CloseFiscalYear.new(fiscal_year: year, opening: "none").run!
    year.reload
  end

  # Le subside à recevoir manque au grand livre : perte de 300 € au lieu d'un bénéfice de 200 €.
  let(:income) { { rooms => -40_000, rent => 70_000, grants => -50_000 } }
  let(:balance) { { bank => -30_000, receivable => 50_000, retained => -20_000 } }

  def record(balances = income.merge(balance), **more)
    described_class.new(fiscal_year: year, balances: balances, source: "Winbooks", **more).run!
  end

  def accounts(**options) = Accounting::AnnualAccounts.new(FiscalYear.find(year.id), **options)
  def row(rows, key) = rows.find { |r| r.key == key }

  it "fait lire les comptes annuels d'après eux, sans toucher au grand livre" do
    expect(accounts.result_cents).to eq(-30_000)
    expect { record }.not_to change { [JournalEntry.count, JournalLine.count] }

    approved = accounts
    expect(approved).to be_approved
    expect(approved.year_label).to eq("2024 (comptes approuvés)")
    expect(approved.result_cents).to eq(20_000)
    expect(row(approved.income_statement, :other_operating_income).amount_cents).to eq(50_000)
    # Le résultat est déjà au 14 : il ne se compte pas une seconde fois.
    expect(row(approved.liabilities, :retained).amount_cents).to eq(20_000)
    expect(row(approved.liabilities, :current_result).amount_cents).to eq(0)
    expect(approved.appropriation.map(&:amount_cents)).to eq([20_000, 0, 20_000])
    expect([approved.total_assets_cents, approved.total_liabilities_cents]).to eq([50_000, 50_000])
    expect(approved.warnings).to eq([])

    expect(accounts(ledger: true)).to have_attributes(approved?: false, result_cents: -30_000)
  end

  it "sert aussi de comparaison à l'exercice suivant" do
    record
    following = Accounting::AnnualAccounts.new(build_fiscal_year(entity, year: 2025))

    expect(following).to have_attributes(approved?: false, previous_label: "2024 (comptes approuvés)", previous_result_cents: 20_000, year_label: "2025")
  end

  it "dit l'écart compte par compte" do
    gap = Accounting::ApprovedGap.new(record)

    expect(gap.income_rows.map { |r| [r.account.code, r.gap_cents] }).to eq([["740003", -50_000]])
    expect(gap.balance_rows.map { |r| r.account.code }).to eq(%w[140000 149999 416000])
    expect(gap).to have_attributes(approved_result_cents: 20_000, ledger_result_cents: -30_000, result_gap_cents: 50_000)
  end

  it "sans bilan, ne montre que le compte de résultats" do
    record(income)

    expect(accounts).to have_attributes(balance_sheet?: false, total_assets_cents: nil, total_liabilities_cents: nil, result_cents: 20_000)
    expect(accounts.assets.map(&:amount_cents).uniq).to eq([nil])
    expect(accounts.appropriation.map(&:amount_cents)).to eq([20_000, nil, nil])
    expect(accounts.warnings.join).to include("n'a pas été enregistré")
    expect(accounts.gap_for(accounts.fiscal_year).balance_rows).to eq([])
  end

  it "dit quand les comptes approuvés ne balancent pas eux-mêmes" do
    record(income.merge(balance, bank => -31_000))

    expect(accounts.warnings.join).to include("ne balancent pas eux-mêmes : 10 €")
  end

  it "remplace l'enregistrement précédent, et le garde en base" do
    first = record
    second = record(income)

    expect(FiscalYear.find(year.id).approved_statement).to eq(second)
    expect(ApprovedStatement.with_deleted { ApprovedStatement.find(first.id).approved_balances.count }).to eq(6)
  end

  it "refuse un exercice ouvert, un compte d'affectation, une source absente" do
    expect { described_class.new(fiscal_year: build_fiscal_year(entity, year: 2025), balances: income, source: "Winbooks").run! }
      .to raise_error(described_class::Refused, /ouvert/)
    expect { record(income.merge(build_general_account(code: "693000", klass: 6, nature: "expense") => 20_000)) }
      .to raise_error(described_class::Refused, /693000/)
    expect { described_class.new(fiscal_year: year, balances: income, source: "").run! }.to raise_error(described_class::Refused, /source/)
  end
end
