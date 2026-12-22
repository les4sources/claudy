require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Le rapprochement bancaire (Michael, 2026-12-22) : la banque contre le grand
# livre, et de quoi l'écart est fait.
RSpec.describe Accounting::BankReconciliation do
  include FinanceBuilders

  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:banque) { build_general_account(code: "550000", name: "Triodos") }
  let!(:fonds) { build_general_account(code: "140000", name: "Résultat reporté", klass: 1, nature: "liability") }
  let!(:locations) { build_general_account(code: "700000", name: "Locations", klass: 7, nature: "revenue") }
  let!(:honoraires) { build_general_account(code: "613000", name: "Honoraires", klass: 6, nature: "expense") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Fondation — Triodos") }

  def a_nouveau(cents)
    post_simple_entry(entity: entity, debit_account: banque, credit_account: fonds, amount_cents: cents,
                      entry_date: Date.new(2026, 1, 1), journal: "opening", label: "À-nouveau")
  end

  def ligne(cents, on, account: nil, status: nil)
    entry = build_cash_entry(triodos, amount_cents: cents, entry_date: on, label: "Ligne #{cents}")
    if account
      entry.cash_allocations.create!(general_account: account, amount_cents: cents, legal_entity: entity)
      Accounting::PostCashEntry.new(cash_entry: entry).run!
    end
    entry.update!(status: status, excluded_reason: "Doublon") if status
    entry
  end

  def releve(on, cents)
    import = CodaImport.create!(filename: "releve-#{on}.cod", sha256: SecureRandom.hex(32), content: "x")
    CodaStatement.create!(coda_import: import, cash_account: triodos, sequence_number: SecureRandom.hex(2),
                          period_year: on.year, old_balance_cents: 0, new_balance_cents: cents, new_balance_date: on)
  end

  def row(on = Date.new(2026, 9, 30)) = described_class.new(legal_entity: entity, date: on).rows.sole

  it "explique l'écart par les lignes pas encore passées et les écritures sans ligne de banque" do
    a_nouveau(500_000)
    ligne(120_000, Date.new(2026, 3, 10), account: locations)
    ligne(-30_000, Date.new(2026, 4, 10), account: honoraires)
    ligne(4_000, Date.new(2026, 5, 5))
    ligne(999, Date.new(2026, 5, 6), status: "excluded")
    releve(Date.new(2026, 6, 30), 594_000)
    ligne(2_500, Date.new(2026, 7, 2))
    post_simple_entry(entity: entity, debit_account: banque, credit_account: locations, amount_cents: 1_000,
                      entry_date: Date.new(2026, 8, 1), label: "Subside reçu en espèces")
    erreur = post_simple_entry(entity: entity, debit_account: banque, credit_account: locations, amount_cents: 7_000,
                               entry_date: Date.new(2026, 8, 2), label: "Erreur")
    Accounting::ReverseEntry.new(journal_entry: erreur, entry_date: Date.new(2026, 8, 3)).run!

    result = row
    expect(result.general_account).to eq(banque)
    expect(result.anchor.date).to eq(Date.new(2026, 6, 30))
    expect(result.bank_cents).to eq(596_500)
    expect(result.ledger_cents).to eq(591_000)
    expect(result.difference_cents).to eq(5_500)
    expect(result).to have_attributes(unposted_cents: 6_500, unposted_count: 2, opening_cents: 500_000, mismatch_cents: 0)
    expect(result.opening_gap_cents).to eq(0)
    expect(result.others.map(&:label)).to eq(["Subside reçu en espèces"])
    expect(result.others_cents).to eq(1_000)
    expect(result.unexplained_cents).to eq(0)
    expect(result).not_to be_reconciled
    expect(result).not_to be_covered(Date.new(2026, 9, 30))
  end

  it "dit rapproché quand tout est passé et que l'à-nouveau suit la banque" do
    a_nouveau(500_000)
    ligne(120_000, Date.new(2026, 3, 10), account: locations)
    releve(Date.new(2026, 12, 31), 620_000)

    result = row(Date.new(2026, 12, 31))
    expect(result).to be_reconciled
    expect(result).to be_covered(Date.new(2026, 12, 31))
  end

  it "montre l'écart d'ouverture quand l'à-nouveau ne suit pas la banque" do
    a_nouveau(480_000)
    releve(Date.new(2026, 1, 31), 500_000)

    result = row(Date.new(2026, 1, 31))
    expect(result.opening_gap_cents).to eq(20_000)
    expect(result.unexplained_cents).to eq(0)
  end

  it "remonte depuis un relevé postérieur à la date" do
    a_nouveau(500_000)
    ligne(3_000, Date.new(2026, 10, 5), account: locations)
    releve(Date.new(2026, 10, 10), 503_000)

    expect(row(Date.new(2026, 9, 30)).bank_cents).to eq(500_000)
  end

  it "ne dit rien de la banque sans relevé" do
    a_nouveau(500_000)

    result = row
    expect(result.bank_cents).to be_nil
    expect(result.difference_cents).to be_nil
    expect(result.ledger_cents).to eq(500_000)
  end

  it "rapproche une caisse sur son comptage validé" do
    caisse_compte = build_general_account(code: "570000", name: "Caisse")
    caisse = build_cash_account(entity, caisse_compte, name: "Caisse", kind: "cash")
    CashCount.create!(cash_account: caisse, counted_on: Date.new(2026, 9, 30), counted_cents: 12_000, status: "validated")
    releve(Date.new(2026, 9, 30), 0)

    caisse_row = described_class.new(legal_entity: entity, date: Date.new(2026, 9, 30)).rows.find { |r| r.general_account == caisse_compte }
    expect(caisse_row.bank_cents).to eq(12_000)
    expect(caisse_row.opening_gap_cents).to eq(12_000)
  end
end
