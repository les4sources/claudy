require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Epic #241, phase 1 — le passage en traitement. C'est LE moment où la note
# devient un document comptable : numéro de pièce, écriture d'achat, et plus
# rien de ce qui décrit la dépense ne bouge.
RSpec.describe ExpenseReports::Process do
  include_context "en décembre 2026"

  include FinanceBuilders

  let(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity, year: 2026) }
  let!(:supplier_account) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:expense_account) { build_general_account(code: "610000", name: "Services et biens divers", klass: 6, nature: "expense") }
  let(:team) { Team.create!(name: "Pôle Technique") }
  let(:human) { Human.create!(name: "Sébastien Test", iban: "BE68539007547034") }

  # Une note de MISSION se remplit en kilomètres, jamais en euros (epic #241,
  # phase 2) : son montant est dérivé, et le modèle refuse une ligne sans
  # distance.
  def build_report(kind: "expenses")
    report = ExpenseReport.create!(kind: kind, human: human, legal_entity: entity,
                                   submitted_on: Date.new(2026, 6, 1))
    if kind == "mileage"
      report.expense_lines.create!(spent_on: Date.new(2026, 5, 28), label: "Yvoir → Gembloux",
                                   supplier_name: "CRA-W", distance_km: 84,
                                   general_account: expense_account, team: team)
      report.expense_lines.create!(spent_on: Date.new(2026, 5, 30), label: "Yvoir → Namur",
                                   distance_km: 40, general_account: expense_account)
    else
      report.expense_lines.create!(spent_on: Date.new(2026, 5, 28), label: "Visserie",
                                   supplier_name: "Brico Yvoir", amount_cents: 2_490,
                                   general_account: expense_account, team: team, receipt_on_paper: true)
      report.expense_lines.create!(spent_on: Date.new(2026, 5, 30), label: "Terreau",
                                   amount_cents: 6_250, general_account: expense_account, receipt_on_paper: true)
    end
    report.reload
  end

  it "attribue la référence, génère l'écriture et fige la note" do
    report = build_report

    described_class.new(expense_report: report, processed_on: Date.new(2026, 6, 10)).run!

    report.reload
    expect(report.status).to eq("processing")
    expect(report.reference).to eq("NF-2026-001")
    expect(report.sequence_number).to eq(1)
    expect(report.fiscal_year).to eq(fiscal_year)
    expect(report.posted_at).to be_present

    entry = report.journal_entry
    expect(entry.journal).to eq("purchases")
    expect(entry.entry_date).to eq(Date.new(2026, 6, 10))
    expect(entry.journal_lines.sum(&:debit_cents)).to eq(8_740)
    expect(entry.journal_lines.sum(&:credit_cents)).to eq(8_740)
  end

  # Sentry CLAUDY-8S : la première note de la SSI prenait NF-2026-001, déjà
  # porté par la Fondation, et l'index unique sur la référence faisait un 500.
  it "donne à la première note d'une autre structure une référence qui lui est propre" do
    described_class.new(expense_report: build_report, processed_on: Date.new(2026, 6, 10)).run!

    ssi = build_legal_entity(name: "Ecolieu d'Ahinvaux SSI", form: "simple_company")
    build_fiscal_year(ssi, year: 2026)
    other = ExpenseReport.create!(kind: "expenses", human: human, legal_entity: ssi,
                                  submitted_on: Date.new(2026, 6, 1))
    other.expense_lines.create!(spent_on: Date.new(2026, 5, 28), label: "Condensateurs",
                                amount_cents: 4_495, general_account: expense_account, receipt_on_paper: true)

    described_class.new(expense_report: other.reload, processed_on: Date.new(2026, 6, 10)).run!

    expect(other.reload.reference).to eq("NF-SSI-2026-001")
    expect(other.sequence_number).to eq(1)
    expect(other.status).to eq("processing")
  end

  it "porte la dette au 440000 avec le tiers du bénéficiaire" do
    report = build_report
    described_class.new(expense_report: report).run!

    credit = report.reload.journal_entry.journal_lines.find { |line| line.credit_cents.positive? }
    expect(credit.general_account.code).to eq("440000")
    expect(credit.third_party.human).to eq(human)
  end

  it "garde le pôle de chaque ligne au débit — c'est ce qui fait l'analytique" do
    report = build_report
    described_class.new(expense_report: report).run!

    debits = report.reload.journal_entry.journal_lines.select { |line| line.debit_cents.positive? }
    expect(debits.size).to eq(2)
    expect(debits.map { |line| line.team&.name }).to contain_exactly("Pôle Technique", nil)
  end

  it "est idempotent : repasser la même note ne crée pas une seconde écriture" do
    report = build_report
    described_class.new(expense_report: report).run!

    expect { Accounting::PostExpenseReport.new(expense_report: report.reload).run! }
      .not_to change { JournalEntry.where(source: report).count }
  end

  it "refuse une note sans ligne" do
    report = ExpenseReport.create!(human: human, legal_entity: entity)

    expect { described_class.new(expense_report: report).run! }
      .to raise_error(described_class::NoLines)
  end

  it "refuse une note qui n'est pas enregistrée" do
    report = build_report
    described_class.new(expense_report: report).run!

    expect { described_class.new(expense_report: report.reload).run! }
      .to raise_error(described_class::BadStatus)
  end

  it "refuse de comptabiliser hors d'un exercice ouvert" do
    report = build_report

    expect { described_class.new(expense_report: report, processed_on: Date.new(2029, 1, 5)).run! }
      .to raise_error(described_class::MissingFiscalYear)
  end

  it "tient deux séquences distinctes pour les frais et les missions" do
    described_class.new(expense_report: build_report).run!
    mission = build_report(kind: "mileage")
    described_class.new(expense_report: mission).run!

    expect(mission.reload.reference).to eq("NM-2026-001")
    described_class.new(expense_report: build_report).run!
    expect(ExpenseReport.where(kind: "expenses").order(:sequence_number).pluck(:reference))
      .to eq(%w[NF-2026-001 NF-2026-002])
  end

  it "ne laisse pas deux notes prendre le même numéro" do
    premiere = build_report
    seconde = build_report

    described_class.new(expense_report: premiere).run!
    described_class.new(expense_report: seconde).run!

    expect([premiere.reload.reference, seconde.reload.reference].uniq.size).to eq(2)
    expect(ExpenseReport.where.not(sequence_number: nil).pluck(:sequence_number).sort).to eq([1, 2])
  end

  # Le compte de charge s'attribue AU TRAITEMENT, pas à la saisie (Michael,
  # 2026-10-18).
  describe "l'attribution des comptes" do
    let!(:fournitures) { build_general_account(code: "604000", name: "Fournitures", klass: 6, nature: "expense") }

    def sans_compte
      report = build_report
      report.expense_lines.update_all(general_account_id: nil)
      report.reload
    end

    it "refuse de traiter une ligne sans compte, en la nommant, sans rien écrire" do
      report = sans_compte

      expect { described_class.new(expense_report: report).run! }
        .to raise_error(described_class::MissingAccount, /Visserie.*Terreau/)
      expect(report.reload).to be_recorded
      expect(report.reference).to be_nil
    end

    it "pose les comptes choisis ligne par ligne, puis passe la note" do
      report = sans_compte
      ids = report.expense_lines.map(&:id)

      described_class.new(expense_report: report,
                          accounts: ids.to_h { |id| [id.to_s, fournitures.id.to_s] }).run!

      expect(report.reload).to be_processing
      debits = report.journal_entry.journal_lines.select { |line| line.debit_cents.positive? }
      expect(debits.map { |line| line.general_account.code }.uniq).to eq(["604000"])
    end

    it "garde les comptes déjà choisis quand le passage échoue sur l'exercice" do
      report = sans_compte
      choix = report.expense_lines.to_h { |line| [line.id, fournitures.id] }

      expect do
        described_class.new(expense_report: report, processed_on: Date.new(2031, 1, 1), accounts: choix).run!
      end.to raise_error(described_class::MissingFiscalYear)
      expect(report.expense_lines.map { |line| line.reload.general_account }).to all(eq(fournitures))
    end
  end

  # Le pôle se corrige au traitement, comme le compte (Michael, 2026-10-19).
  describe "le pôle au traitement" do
    let(:nature) { Team.create!(name: "Pôle Nature") }

    it "pose le pôle choisi, ou le retire, et l'écriture le porte" do
      report = build_report
      visserie, terreau = report.expense_lines.sort_by(&:spent_on)

      described_class.new(expense_report: report,
                          teams: { visserie.id.to_s => "", terreau.id.to_s => nature.id.to_s }).run!

      expect(visserie.reload.team).to be_nil
      expect(terreau.reload.team).to eq(nature)
      debits = report.reload.journal_entry.journal_lines.select { |line| line.debit_cents.positive? }
      expect(debits.map { |line| line.team&.name }).to contain_exactly(nil, "Pôle Nature")
    end

    it "laisse le pôle saisi quand rien n'est choisi pour la ligne" do
      report = build_report
      described_class.new(expense_report: report).run!

      expect(report.reload.expense_lines.map { |line| line.team&.name }).to contain_exactly("Pôle Technique", nil)
    end

    it "refuse un pôle inconnu" do
      report = build_report
      line = report.expense_lines.first

      expect { described_class.new(expense_report: report, teams: { line.id => 0 }).run! }
        .to raise_error(described_class::UnknownTeam)
      expect(report.reload).to be_recorded
    end
  end
end
