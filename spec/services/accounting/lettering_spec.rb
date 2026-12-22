require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Le lettrage des comptes de tiers (Michael, 2026-12-22, clôture 2026).
RSpec.describe "Lettrage des comptes de tiers" do
  include FinanceBuilders

  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:honoraires) { build_general_account(code: "613000", name: "Honoraires", klass: 6, nature: "expense") }
  let(:gaelle) { ThirdParty.create!(code: "DEFAYS", name: "Gaëlle de Fays", kind: "supplier") }
  let(:voo) { ThirdParty.create!(code: "VOO", name: "VOO", kind: "supplier") }
  let(:items) { Accounting::OpenItems.new(legal_entity: entity, side: "suppliers") }

  def facture(cents, tiers, on: Date.new(2026, 3, 1))
    Accounting::PostDocument.new(legal_entity: entity, journal: "purchases", entry_date: on, label: "Facture",
                                 lines: [{ account: honoraires, debit_cents: cents },
                                         { account: fournisseurs, credit_cents: cents, third_party: tiers }]).run!
                            .journal_lines.find_by(general_account: fournisseurs)
  end

  def paiement(cents, tiers, on: Date.new(2026, 4, 1))
    Accounting::PostDocument.new(legal_entity: entity, journal: "bank", entry_date: on, label: "Paiement",
                                 lines: [{ account: fournisseurs, debit_cents: cents, third_party: tiers },
                                         { account: banque, credit_cents: cents }]).run!
                            .journal_lines.find_by(general_account: fournisseurs)
  end

  it "lettre une facture et son paiement, qui sortent des postes ouverts" do
    lines = [facture(18_000, gaelle), paiement(18_000, gaelle)]

    lettering = Accounting::LetterLines.new(lines: lines).run!

    expect(lettering.code).to eq("A")
    expect(lines.map { |l| l.reload.lettering }).to all(eq(lettering))
    expect(items.open_lines).to be_empty
  end

  it "refuse ce qui ne fait pas zéro, mélange les tiers ou n'a pas de tiers" do
    expect { Accounting::LetterLines.new(lines: [facture(18_000, gaelle), paiement(10_000, gaelle)]).run! }
      .to raise_error(Accounting::LetterLines::Refused, /il reste 80,00 € au crédit/)
    expect { Accounting::LetterLines.new(lines: [facture(5_000, gaelle), paiement(5_000, voo)]).run! }
      .to raise_error(Accounting::LetterLines::Refused, /même tiers/)
    expect { Accounting::LetterLines.new(lines: [facture(5_000, gaelle), paiement(5_000, nil)]).run! }
      .to raise_error(Accounting::LetterLines::Refused, /attribue d'abord un tiers/)
  end

  it "délettre sans toucher aux écritures" do
    lines = [facture(18_000, gaelle), paiement(18_000, gaelle)]
    lettering = Accounting::LetterLines.new(lines: lines).run!

    Accounting::UnletterLines.new(lettering: lettering).run!

    expect(items.open_lines.count).to eq(2)
    expect(Lettering.count).to eq(0)
  end

  it "lettre seul les paires exactes, ou tout un tiers soldé" do
    facture(18_000, gaelle)
    facture(9_000, gaelle)
    paiement(18_000, gaelle)
    facture(4_000, voo)
    paiement(1_500, voo)
    paiement(2_500, voo)

    count = Accounting::AutoLetter.new(open_items: items, third_party_ids: [gaelle.id, voo.id]).run!

    expect(count).to eq(2)
    expect(items.open_lines.map(&:amount_cents)).to eq([9_000])
  end

  it "résume les postes ouverts par tiers, les lignes sans tiers d'abord" do
    facture(18_000, gaelle)
    paiement(3_000, nil)

    summary = items.summaries
    expect(summary.map(&:name)).to eq(["(sans tiers)", "Gaëlle de Fays"])
    expect(summary.last.due_cents).to eq(18_000)
  end

  it "donne un tiers à un paiement passé sans, et à son affectation de banque" do
    compte = build_cash_account(entity, banque)
    entry = build_cash_entry(compte, amount_cents: -3_000, entry_date: Date.new(2026, 4, 2))
    entry.cash_allocations.create!(general_account: fournisseurs, amount_cents: -3_000, legal_entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry).run!
    line = JournalLine.find_by(general_account: fournisseurs)

    Accounting::AssignThirdParty.new(line: line, third_party: gaelle).run!

    expect(line.reload.third_party).to eq(gaelle)
    expect(entry.cash_allocations.first.reload.third_party).to eq(gaelle)
    expect { Accounting::AssignThirdParty.new(line: line, third_party: voo).run! }
      .to raise_error(Accounting::AssignThirdParty::Refused, /déjà un tiers/)
  end

  it "numérote les lettrages A, B… Z, AA" do
    expect([1, 2, 26, 27, 28, 702].map { |n| Lettering.code_for(n) }).to eq(%w[A B Z AA AB ZZ])
  end
end
