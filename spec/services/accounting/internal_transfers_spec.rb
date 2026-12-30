require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Quel virement interne n'a pas son retour (demande de Gaëlle, 2026-12-29).
RSpec.describe Accounting::InternalTransfers do
  include FinanceBuilders

  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:virements) { build_general_account(code: "580000", name: "Virements internes") }
  let!(:banque) { build_general_account(code: "550000", name: "Triodos") }
  let!(:especes) { build_general_account(code: "570000", name: "Caisse") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Triodos") }
  let!(:caisse) { build_cash_account(entity, especes, name: "Caisse", kind: "cash") }
  let!(:camille) { Human.create!(name: "Camille Dupont", email: "camille@example.com", iban: "BE68 5390 0754 7034") }

  def mouvement(compte, cents, on, label = "Virement", account: virements, document: nil, **attributes)
    entry = build_cash_entry(compte, amount_cents: cents, entry_date: Date.parse(on), label: label)
    entry.update!(attributes) if attributes.any?
    if account
      entry.cash_allocations.create!(general_account: account, amount_cents: cents, legal_entity: entity, document: document)
      Accounting::PostCashEntry.new(cash_entry: entry).run!
    end
    entry
  end

  def ligne(entry) = JournalLine.joins(:journal_entry).find_by(general_account: virements, journal_entries: { source_type: "CashEntry", source_id: entry.id })
  def transfers(on = "2026-12-31") = described_class.new(legal_entity: entity, date: Date.parse(on))
  def ouverts(on = "2026-12-31") = transfers(on).open_groups.map { |group| [group.main.label, group.cents] }
  def solde(on = "2026-12-31") = Accounting::Balances.new(entity).through(Date.parse(on), only: [virements.id])[virements.id].to_i

  after { expect(transfers.balance_cents).to eq(solde) }

  it "met en face un départ et son arrivée, et garde ouvert ce qui n'est pas revenu" do
    mouvement(caisse, -10_000, "2026-04-18", "Cash Camille")
    mouvement(triodos, 10_000, "2026-04-20", "Remboursement caisse")
    mouvement(caisse, -2_500, "2026-07-18", "Emprunt Camille")

    group = transfers.open_groups.sole
    expect(group).to have_attributes(cents: 2_500, person: camille)
    expect(group).to be_cash_exit
    expect(transfers.matched_groups.sole.how).to eq("pair")
    expect(ouverts("2026-04-19")).to eq([["Cash Camille", 10_000]])
  end

  it "prend l'arrivée la plus proche, et rien de trop loin" do
    mouvement(caisse, -5_000, "2026-01-10", "Janvier")
    mouvement(caisse, -5_000, "2026-06-10", "Juin")
    mouvement(triodos, 5_000, "2026-06-12", "Arrivée")

    expect(ouverts).to eq([["Janvier", 5_000]])
  end

  it "retrouve plus loin un gros montant qui n'a qu'un seul vis-à-vis" do
    mouvement(triodos, -1_150_000, "2026-02-28", "Vers l'épargne")
    mouvement(triodos, 1_150_000, "2026-05-08", "Retour")

    expect(transfers.matched_groups.sole.how).to eq("far")
  end

  it "ne garde que le reste d'un emprunt rendu à moitié par la même personne, reconnue à son IBAN" do
    mouvement(caisse, -10_000, "2026-01-30", "Camille caisse à banque")
    mouvement(triodos, 5_000, "2026-01-31", "Versement", counterparty_iban: "BE68539007547034")

    group = transfers.open_groups.sole
    expect(group).to have_attributes(cents: 5_000, how: "partial")
    expect(group.main.label).to eq("Camille caisse à banque")
  end

  it "reconnaît un départ rendu en plusieurs fois, seulement si une seule combinaison tombe juste" do
    mouvement(caisse, -9_000, "2026-03-01", "Départ")
    mouvement(triodos, 6_000, "2026-03-05", "Un")
    mouvement(triodos, 3_000, "2026-03-08", "Deux")
    expect(transfers.open_groups).to be_empty
    expect(transfers.matched_groups.sole.how).to eq("several")

    mouvement(caisse, -4_000, "2026-09-01", "Ambigu")
    3.times { |i| mouvement(triodos, 2_000, "2026-09-0#{i + 2}", "Vingt #{i}") }
    expect(ouverts.map(&:last)).to eq([4_000, -2_000, -2_000, -2_000])
  end

  it "met en face les deux moitiés d'un versement Stripe, même à des dates éloignées" do
    payout = StripePayout.create!(account_key: "claudy", stripe_id: "po_1", amount_cents: 48_694, arrival_date: Date.new(2026, 4, 1), status: "paid")
    stripe = build_cash_account(entity, build_general_account(code: "551000", name: "Stripe"), name: "Stripe", kind: "stripe")
    mouvement(stripe, -48_694, "2026-04-01", "Versement po_1", document: payout)
    mouvement(triodos, 48_694, "2026-09-01", "Stripe", document: payout)

    expect(transfers.matched_groups.sole.how).to eq("payout")
  end

  it "oublie une écriture contre-passée" do
    entry = mouvement(caisse, -7_000, "2026-05-01", "Erreur")
    Accounting::ReverseEntry.new(journal_entry: ligne(entry).journal_entry, entry_date: Date.new(2026, 11, 1)).run!

    expect(transfers.open_groups).to be_empty
    expect(transfers.matched_groups.sole.how).to eq("reversal")
  end

  it "propose l'autre moitié restée à affecter, pas un paiement quelconque du même montant" do
    mouvement(caisse, -16_000, "2026-10-10", "Cash")
    piste = mouvement(triodos, 16_000, "2026-10-18", "Remboursement", account: nil)
    mouvement(triodos, 16_000, "2026-10-12", "Repas", account: build_general_account(code: "700000", name: "Repas", klass: 7, nature: "revenue"))
    mouvement(triodos, -16_000, "2026-10-12", "Sens contraire", account: nil)

    expect(transfers.open_groups.sole.leads).to eq([piste])
  end

  describe "l'à-nouveau" do
    let!(:before) { build_fiscal_year(entity, year: 2025) }
    let!(:reporte) { build_general_account(code: "140000", name: "Résultat reporté", klass: 1, nature: "liability") }

    def a_nouveau(cents)
      post_simple_entry(entity: entity, debit_account: virements, credit_account: reporte, amount_cents: cents,
                        entry_date: Date.new(2026, 1, 1), journal: "opening", label: "À-nouveau")
    end

    it "se lit ligne par ligne quand l'année d'avant l'explique, et se solde l'année suivante" do
      mouvement(caisse, -3_000, "2025-12-28", "Emprunt de décembre")
      mouvement(caisse, -1_000, "2025-11-28", "Jamais rendu")
      a_nouveau(4_000)
      mouvement(triodos, 3_000, "2026-01-04", "Rendu")

      expect(ouverts).to eq([["Jamais rendu", 1_000]])
      expect(transfers.carried_groups.size).to eq(1)
      expect(transfers.cash_exits).to be_empty
    end

    it "reste en bloc quand l'année d'avant ne donne pas le même montant" do
      mouvement(caisse, -3_000, "2025-12-28", "Emprunt de décembre")
      a_nouveau(4_850)
      mouvement(triodos, 4_850, "2026-01-04", "Même montant")

      expect(ouverts.map(&:last)).to contain_exactly(4_850, -4_850)
      expect(transfers.open_groups.count(&:opening?)).to eq(1)
    end
  end

  describe "pointer à la main" do
    def pointer(*entries) = Accounting::LetterLines.new(lines: entries.map { |entry| ligne(entry) }).run!

    it "garde ouvert ce qui manque, et passe avant tout rapprochement automatique" do
      grand = mouvement(caisse, -10_000, "2026-02-01", "Grand")
      petit = mouvement(triodos, 4_000, "2026-08-01", "Petit")
      mouvement(caisse, -4_000, "2026-07-30", "Autre")
      lettering = pointer(grand, petit)

      expect(ouverts).to eq([["Grand", 6_000], ["Autre", 4_000]])
      Accounting::UnletterLines.new(lettering: lettering).run!
      expect(ouverts).to eq([["Grand", 10_000]])
    end

    it "refuse des lignes du même sens" do
      expect { pointer(mouvement(caisse, -100, "2026-02-01"), mouvement(caisse, -200, "2026-02-01")) }
        .to raise_error(Accounting::LetterLines::Refused, /même sens/)
    end
  end
end
