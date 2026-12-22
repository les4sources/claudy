require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les opérations diverses tapées à la main (Michael, 2026-12-22) : passer,
# extourner au 1er jour de l'exercice suivant, contre-passer.
RSpec.describe Accounting::PostManualEntry do
  include FinanceBuilders

  let(:entity) { build_legal_entity }
  let!(:year_2026) { build_fiscal_year(entity, year: 2026) }
  let(:accrued) { build_general_account(code: "491000", name: "Produits acquis", klass: 4, nature: "asset") }
  let(:revenue) { build_general_account(code: "700000", name: "Locations", klass: 7, nature: "revenue") }
  let(:to_impute) { build_general_account(code: "492000", name: "Charges à imputer", klass: 4, nature: "liability") }
  let(:energy) { build_general_account(code: "612001", name: "Électricité", klass: 6, nature: "expense") }
  let(:bank) { build_general_account(code: "550000", name: "Banque") }
  let(:user) { User.create!(email: "od@les4sources.be", password: "password123") }
  let(:region) { ThirdParty.create!(name: "Région wallonne", kind: "customer") }

  def lines(debit, credit, cents, third_party: nil)
    [{ account_id: debit.id, debit_cents: cents, third_party_id: third_party&.id },
     { account_id: credit.id, credit_cents: cents }]
  end

  def post(**overrides)
    Accounting::PostManualEntry.new(
      legal_entity: entity, entry_date: Date.new(2026, 12, 31), label: "Produits acquis 2026",
      reason: "Subside 2026 versé en mars 2027", lines: lines(accrued, revenue, 150_000, third_party: region), user: user,
      **overrides
    ).run!
  end

  def refusal(**overrides)
    post(**overrides)
  rescue Accounting::PostManualEntry::Refused => e
    e.errors
  end

  it "passe une opération équilibrée au journal des opérations diverses" do
    od = post

    entry = od.journal_entry
    expect(entry.journal).to eq("misc")
    expect(entry.reference).to eq("Opérations diverses 2026/1")
    expect(entry.entry_date).to eq(Date.new(2026, 12, 31))
    expect(entry.journal_lines.map { |l| [l.general_account.code, l.debit_cents, l.credit_cents] })
      .to contain_exactly(["491000", 150_000, 0], ["700000", 0, 150_000])
    expect(entry.journal_lines.find { |l| l.general_account == accrued }.third_party).to eq(region)
    expect(od.user).to eq(user)
    expect(entry.whodunnit).to include("od@les4sources.be", "Subside 2026")
  end

  it "ignore les lignes laissées vides" do
    od = post(lines: lines(accrued, revenue, 10_000) + [{ account_id: "", debit_cents: nil, credit_cents: nil }])

    expect(od.journal_entry.journal_lines.size).to eq(2)
  end

  it "refuse une opération déséquilibrée, sans rien écrire" do
    errors = refusal(lines: [{ account_id: accrued.id, debit_cents: 10_000 }, { account_id: revenue.id, credit_cents: 9_000 }])

    expect(errors["lines"]).to include("pas équilibrée")
    expect(ManualEntry.count).to eq(0)
    expect(JournalEntry.count).to eq(0)
  end

  it "dit, ligne par ligne, ce qui manque" do
    errors = refusal(lines: [{ account_id: "", debit_cents: 10_000 }, { account_id: revenue.id, debit_cents: 5, credit_cents: 5 }])

    expect(errors["lines.0.account_id"]).to eq("Choisis un compte.")
    expect(errors["lines.1.amount"]).to include("jamais les deux")
  end

  it "exige un libellé, un motif et deux lignes" do
    errors = refusal(label: " ", reason: "", lines: [{ account_id: accrued.id, debit_cents: 100 }])

    expect(errors.keys).to include("label", "reason", "lines")
  end

  it "refuse un compte de trésorerie relié à une banque" do
    build_cash_account(entity, bank)

    errors = refusal(lines: lines(bank, revenue, 10_000))

    expect(errors["lines.0.account_id"]).to include("compte de trésorerie")
  end

  it "refuse les comptes d'affectation du résultat" do
    appropriation = build_general_account(code: "693000", name: "Perte à reporter", klass: 6, nature: "expense")

    errors = refusal(lines: lines(appropriation, revenue, 10_000))

    expect(errors["lines.0.account_id"]).to include("clôture")
  end

  it "refuse un exercice clôturé ou absent" do
    build_fiscal_year(entity, year: 2025, status: "closed")

    expect(refusal(entry_date: Date.new(2025, 12, 31))["entry_date"]).to include("clôturé")
    expect(refusal(entry_date: Date.new(2028, 1, 1))["entry_date"]).to include("crée-le")
  end

  it "prévient, sans refuser, quand le mois est déjà arrêté" do
    MonthClosing.create!(period_month: Date.new(2026, 12, 1), closed_at: Time.current)

    expect(described_class.warnings(Date.new(2026, 12, 31)).first).to include("Décembre 2026 est déjà arrêté")
    expect { post }.to change(ManualEntry, :count).by(1)
  end

  describe Accounting::ExtourneManualEntry do
    let!(:year_2027) { build_fiscal_year(entity, year: 2027) }

    it "passe la même opération à l'envers au 1er jour de l'exercice suivant" do
      od = post

      extourne = described_class.new(manual_entry: od, user: user).run!

      entry = extourne.journal_entry
      expect(entry.entry_date).to eq(Date.new(2027, 1, 1))
      expect(entry.fiscal_year).to eq(year_2027)
      expect(entry.journal_lines.map { |l| [l.general_account.code, l.debit_cents, l.credit_cents] })
        .to contain_exactly(["491000", 0, 150_000], ["700000", 150_000, 0])
      expect(entry.journal_lines.find { |l| l.general_account == accrued }.third_party).to eq(region)
      expect(extourne.extourne_of).to eq(od.journal_entry)
      expect(od.reload.extourne).to eq(extourne)
      expect(extourne.reason).to include("Opérations diverses 2026/1")
    end

    it "n'extourne qu'une fois, et jamais une extourne" do
      od = post
      extourne = described_class.new(manual_entry: od).run!

      expect { described_class.new(manual_entry: od).run! }.to raise_error(Accounting::PostManualEntry::Refused, /déjà extournée/)
      expect { described_class.new(manual_entry: extourne).run! }.to raise_error(Accounting::PostManualEntry::Refused, /ne s'extourne pas/)
    end

    it "fonctionne quand l'exercice de l'opération est clôturé depuis" do
      od = post
      year_2026.update_columns(status: "closed")

      expect(described_class.new(manual_entry: od.reload).run!.entry_date).to eq(Date.new(2027, 1, 1))
    end

    it "refuse quand l'exercice suivant n'existe pas" do
      year_2027.destroy!
      od = post

      expect { described_class.new(manual_entry: od).run! }.to raise_error(Accounting::PostManualEntry::Refused, /crée-le/)
    end
  end

  describe Accounting::ReverseManualEntry do
    it "contre-passe à la date choisie, motif à l'appui" do
      od = post(entry_date: Date.new(2026, 6, 30))

      mirror = described_class.new(manual_entry: od, entry_date: Date.new(2026, 7, 2), reason: "Mauvais compte", user: user).run!

      expect(mirror.reversal_of).to eq(od.journal_entry)
      expect(mirror.entry_date).to eq(Date.new(2026, 7, 2))
      expect(mirror.whodunnit).to include("Mauvais compte")
      expect(od.reload).to be_reversed
    end

    it "exige un motif et une date qui ne précède pas l'opération" do
      od = post(entry_date: Date.new(2026, 6, 30))

      expect { described_class.new(manual_entry: od, entry_date: Date.new(2026, 7, 2), reason: "").run! }
        .to raise_error(Accounting::PostManualEntry::Refused) { |e| expect(e.errors).to have_key("reason") }
      expect { described_class.new(manual_entry: od, entry_date: Date.new(2026, 6, 1), reason: "Erreur").run! }
        .to raise_error(Accounting::PostManualEntry::Refused) { |e| expect(e.errors["entry_date"]).to include("ne précède pas") }
    end

    it "demande de contre-passer d'abord l'extourne" do
      build_fiscal_year(entity, year: 2027)
      od = post
      Accounting::ExtourneManualEntry.new(manual_entry: od).run!

      expect { described_class.new(manual_entry: od.reload, entry_date: Date.new(2027, 1, 5), reason: "Erreur").run! }
        .to raise_error(Accounting::PostManualEntry::Refused, /contre-passe d'abord l'extourne/)
    end
  end
end
