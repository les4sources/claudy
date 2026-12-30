require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les montants reportés de l'année d'avant (demande de Gaëlle, 2026-12-30).
RSpec.describe Accounting::CarriedItems do
  include FinanceBuilders

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:y2025) { build_fiscal_year(entity, year: 2025) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:acquis) { build_general_account(code: "491000", name: "Produits acquis", klass: 4) }
  let!(:a_imputer) { build_general_account(code: "492000", name: "Charges à imputer", klass: 4, nature: "liability") }
  let!(:a_reporter) { build_general_account(code: "490000", name: "Charges à reporter", klass: 4) }
  let!(:epicerie) { build_general_account(code: "700001", name: "Épicerie", klass: 7, nature: "revenue") }
  let!(:loyers) { build_general_account(code: "610100", name: "Loyers", klass: 6, nature: "expense") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Triodos") }
  let(:y2026) { entity.reload.fiscal_years.find { |year| year.starts_on.year == 2026 } }

  def od(debit, credit, cents, date, label: "OD")
    post_simple_entry(entity: entity.reload, debit_account: debit, credit_account: credit, amount_cents: cents, entry_date: date, label: label)
  end

  def cloturer(year = y2025) = Accounting::CloseFiscalYear.new(fiscal_year: year.reload).run!

  def recette(cents, date, account: nil, label: "Virement")
    build_cash_entry(triodos, amount_cents: cents, entry_date: date, label: label).tap do |entry|
      next unless account

      allocate(entry, account: account, amount_cents: cents, entity: entity)
      Accounting::PostCashEntry.new(cash_entry: entry).run!
    end
  end

  def carried(year = y2026) = described_class.new(fiscal_year: year)
  def compte(code, year = y2026) = carried(year).accounts.find { |account| account.general_account.code == code }

  def solder(item, account, **target)
    Accounting::SettleCarriedItem.new(fiscal_year: y2026, account_id: account.id, line_id: item.line.id, user: user, **target).run!
  end

  it "retrouve les lignes derrière l'à-nouveau, sans celles déjà soldées en 2025" do
    od(acquis, epicerie, 5_000, Date.new(2025, 3, 1), label: "Soldé en 2025")
    recette(5_000, Date.new(2025, 4, 1), account: acquis)
    od(acquis, epicerie, 20_000, Date.new(2025, 12, 31), label: "Épicerie décembre")
    od(acquis, epicerie, 7_550, Date.new(2025, 12, 31), label: "Bar décembre")
    cloturer

    account = compte("491000")
    expect(account.items.map { |i| [i.line.label || i.line.journal_entry.label, i.cents] }).to eq([["Épicerie décembre", 20_000], ["Bar décembre", 7_550]])
    expect(account.open_cents).to eq(27_550)
  end

  it "impute les paiements de l'exercice : le même montant d'abord, le reste sur le plus ancien" do
    od(acquis, epicerie, 17_000, Date.new(2025, 1, 5), label: "Ancien")
    od(acquis, epicerie, 7_000, Date.new(2025, 12, 31), label: "Subside")
    cloturer
    recette(600, Date.new(2026, 1, 10), account: acquis)
    recette(7_000, Date.new(2026, 1, 22), account: acquis)
    # Une nouvelle régularisation de 2026 n'est pas un montant reporté.
    od(acquis, epicerie, 900, Date.new(2026, 12, 31))

    account = compte("491000")
    expect(account.items.map { |i| [i.cents, i.open_cents] }).to eq([[17_000, 16_400], [7_000, 0]])
    expect(account.settled_items.sole.settlements.sum(&:last)).to eq(7_000)
  end

  it "garde la ligne de l'à-nouveau quand 2025 ne l'explique pas" do
    build_fiscal_year(entity, year: 2026)
    od(acquis, epicerie, 1_000, Date.new(2025, 12, 31))
    post_simple_entry(entity: entity.reload, debit_account: acquis, credit_account: banque, amount_cents: 4_000, entry_date: Date.new(2026, 1, 1), journal: "opening")

    item = compte("491000").items.sole
    expect(item).to have_attributes(cents: 4_000)
    expect(item.line.journal_entry.journal).to eq("opening")
  end

  it "lit une ouverture passée en opération diverse, sans exercice d'avant" do
    srl = build_legal_entity(name: "SRL", form: "srl")
    year = build_fiscal_year(srl, year: 2026)
    post_simple_entry(entity: srl.reload, debit_account: banque, credit_account: a_imputer, amount_cents: 2_500, entry_date: Date.new(2026, 1, 1))

    expect(compte("492000", year).items.sole).to have_attributes(cents: -2_500, open_cents: -2_500)
  end

  it "remonte d'exercice en exercice jusqu'à la première écriture" do
    od(acquis, epicerie, 1_000, Date.new(2025, 6, 1), label: "Origine")
    od(acquis, epicerie, 3_000, Date.new(2025, 7, 1), label: "Autre")
    cloturer
    recette(3_000, Date.new(2026, 2, 1), account: acquis)
    cloturer(y2026)

    y2027 = entity.reload.fiscal_years.find { |year| year.starts_on.year == 2027 }
    item = compte("491000", y2027).items.sole
    expect(item.cents).to eq(1_000)
    expect(item.line.journal_entry.label).to eq("Origine")
  end

  it "ignore une écriture contre-passée" do
    od(acquis, epicerie, 2_000, Date.new(2025, 12, 31))
    cloturer
    entry = recette(2_000, Date.new(2026, 2, 1), account: acquis)
    Accounting::UnpostCashEntry.new(cash_entry: entry).run!

    expect(compte("491000").open_cents).to eq(2_000)
  end

  describe "le mouvement du même montant" do
    before do
      od(acquis, epicerie, 20_000, Date.new(2025, 12, 31), label: "Épicerie décembre")
      od(loyers, a_imputer, 60_500, Date.new(2025, 12, 31), label: "Loyer T4")
      cloturer
    end

    it "cherche dans le bon sens, dans l'exercice et la structure" do
      a_affecter = recette(20_000, Date.new(2026, 1, 14))
      recette(-20_000, Date.new(2026, 1, 15))
      recette(20_100, Date.new(2026, 1, 15))
      ailleurs = recette(20_000, Date.new(2026, 1, 20), account: epicerie)
      autre = build_cash_account(build_legal_entity(name: "SRL", form: "srl"), build_general_account(code: "550100"), name: "Beobank")
      build_cash_entry(autre, amount_cents: 20_000, entry_date: Date.new(2026, 1, 14))

      account = compte("491000")
      found = carried.candidates(account, account.items.sole)
      expect(found.cash_entries).to eq([a_affecter])
      expect(found.journal_lines.map { |line| line.journal_entry.source }).to eq([ailleurs])
      expect(found.count).to eq(2)
    end

    it "affecte et comptabilise la ligne de banque encore à affecter" do
      entry = recette(-60_500, Date.new(2026, 2, 25))

      solder(compte("492000").items.sole, a_imputer, cash_entry_id: entry.id)

      expect(entry.reload).to be_posted
      expect(entry.cash_allocations.sole.general_account).to eq(a_imputer)
      expect(compte("492000").open_items).to be_empty
    end

    it "déplace la ligne comptée une seconde fois en produit" do
      entry = recette(20_000, Date.new(2026, 1, 20), account: epicerie)
      line = entry.journal_entry.journal_lines.find_by!(general_account: epicerie)

      expect { solder(compte("491000").items.sole, acquis, journal_line_id: line.id) }.not_to change(JournalEntry, :count)

      expect(line.reload.general_account).to eq(acquis)
      expect(entry.cash_allocations.sole.general_account).to eq(acquis)
      expect(compte("491000").open_items).to be_empty
    end

    it "refuse un montant déjà soldé ou un mouvement d'un autre montant" do
      item = compte("491000").items.sole
      premier = recette(20_000, Date.new(2026, 1, 14))
      second = recette(20_000, Date.new(2026, 1, 15))
      autre = recette(19_999, Date.new(2026, 1, 16))

      expect { solder(item, acquis, cash_entry_id: autre.id) }.to raise_error(Accounting::SettleCarriedItem::Refused, /plus à affecter/)
      solder(item, acquis, cash_entry_id: premier.id)
      expect { solder(item, acquis, cash_entry_id: second.id) }.to raise_error(Accounting::SettleCarriedItem::Refused, /plus ouvert/)
      expect(second.reload).to have_attributes(status: "pending")
      expect(second.cash_allocations).to be_empty
    end

    it "refuse un compte désactivé, sans rien écrire" do
      entry = recette(20_000, Date.new(2026, 1, 14))
      acquis.update!(active: false)

      expect { solder(compte("491000").items.sole, acquis, cash_entry_id: entry.id) }.to raise_error(Accounting::SettleCarriedItem::Refused, /désactivé/)
      expect(entry.reload.cash_allocations).to be_empty
    end
  end

  it "ne cherche pas de mouvement pour une charge déjà payée : elle s'extourne" do
    od(a_reporter, loyers, 34_336, Date.new(2025, 12, 31))
    cloturer
    recette(34_336, Date.new(2026, 1, 5))

    account = compte("490000")
    expect(account.settled_by).to eq(:reversal)
    expect(carried.candidates(account, account.items.sole).count).to eq(0)
  end
end
