require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les journaux d'un exercice (Michael, 2026-12-22) : un par nature, et un par
# compte de banque ou de caisse.
RSpec.describe Accounting::JournalBook do
  include FinanceBuilders

  let!(:entity) { build_legal_entity }
  let!(:year) { build_fiscal_year(entity) }
  let!(:triodos_account) { build_general_account(code: "550000", name: "Triodos") }
  let!(:epargne_account) { build_general_account(code: "551000", name: "Épargne") }
  let!(:energie) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:triodos) { build_cash_account(entity, triodos_account, name: "Triodos") }
  let!(:epargne) { build_cash_account(entity, epargne_account, name: "Épargne") }
  let(:book) { described_class.new(year) }

  def banque(cash_account, cents, on: Date.new(2026, 6, 15), account: energie)
    entry = build_cash_entry(cash_account, amount_cents: cents, entry_date: on)
    allocate(entry, account: account, amount_cents: cents, entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry).run!
    entry
  end

  it "ouvre un journal par compte de banque, sans toucher aux numéros" do
    banque(triodos, -10_000)
    banque(epargne, -2_000)
    post_simple_entry(entity: entity, debit_account: energie, credit_account: triodos_account, journal: "purchases")

    expect(book.journals.map { |j| [j.label, j.count, j.total_cents] }).to eq(
      [["Achats", 1, 10_000], ["Banque · Triodos", 1, 10_000], ["Banque · Épargne", 1, 2_000]].sort_by { |l, *| l == "Achats" ? "" : l }
    )
    expect(JournalEntry.in_journal("bank").order(:number).pluck(:number)).to eq([1, 2])
  end

  it "range un virement interne dans le journal du compte d'où vient la ligne" do
    banque(epargne, -5_000, account: triodos_account)

    expect(book.journals.map(&:label)).to eq(["Banque · Épargne"])
  end

  it "garde dans leur journal une passation annulée et sa contre-passation" do
    entry = banque(epargne, -5_000, account: triodos_account)
    Accounting::UnpostCashEntry.new(cash_entry: entry).run!

    expect(book.journals.map { |j| [j.key, j.count] }).to eq([["bank-#{epargne.id}", 2]])
  end

  it "filtre par mois et cherche dans les libellés, les tiers et les comptes, sans accents" do
    banque(triodos, -10_000, on: Date.new(2026, 3, 5))
    banque(triodos, -20_000, on: Date.new(2026, 6, 5))
    journal = book.journals.sole

    expect(journal.counts_by_month).to eq(Date.new(2026, 3, 1) => 1, Date.new(2026, 6, 1) => 1)
    expect(book.entries(journal, month: Date.new(2026, 3, 1)).map(&:entry_date)).to eq([Date.new(2026, 3, 5)])
    expect(book.entries(journal, query: "energie virement").count).to eq(2)
    expect(book.entries(journal, query: "612").count).to eq(2)
    expect(book.entries(journal, query: "boulangerie").count).to eq(0)
  end

  it "dit les numéros qui manquent" do
    3.times { post_simple_entry(entity: entity, debit_account: energie, credit_account: triodos_account) }
    expect(book.missing_numbers).to be_empty

    JournalEntry.find_by(number: 2).update_columns(deleted_at: Time.current)
    expect(described_class.new(year).missing_numbers).to eq("misc" => [2])
  end

  it "donne l'écriture d'avant et celle d'après dans le même journal" do
    ids = [banque(triodos, -100, on: Date.new(2026, 1, 5)), banque(triodos, -200, on: Date.new(2026, 2, 5)),
           banque(triodos, -300, on: Date.new(2026, 3, 5))].map { |e| e.reload.journal_entry.id }
    banque(epargne, -100, on: Date.new(2026, 2, 6))

    expect(book.neighbours(JournalEntry.find(ids[1]))).to eq([ids[0], ids[2]])
    expect(book.neighbours(JournalEntry.find(ids[0]))).to eq([nil, ids[1]])
    expect(book.neighbours(JournalEntry.find(ids[2]))).to eq([ids[1], nil])
  end
end
