require "rails_helper"

# La frise de l'année d'un compte (Michael, 2026-12-06) : une case par poste et
# par mois. Ce qui reste dû vient du lettrage de `Outstanding` ; la frise ne
# fait que le ranger par mois.
RSpec.describe MemberAccounts::YearStrip do
  let(:household) { Household.create!(name: "Chevêche", kind: "resident") }
  let(:account) { MemberAccount.create!(kind: "household", household: household, name: "Chevêche") }
  let(:today) { Date.new(2026, 12, 6) }

  def conso(date, cents, flow: "bar", label: "Conso")
    account.account_entries.create!(entry_date: date, amount_cents: cents, label: label, flow: flow)
  end

  def reglement(date, cents, flow: "bar")
    account.account_entries.create!(entry_date: date, amount_cents: -cents, label: "Règlement",
                                    kind: "settlement", flow: flow)
  end

  def frise(annee: nil) = described_class.new(account.reload, annee: annee, today: today)
  def kase(f, flow, mois) = f.rangs.find { |r| r.flow == flow }.cases[mois - 1]

  it "colore chaque mois selon ce que le lettrage en a éteint" do
    conso(Date.new(2026, 5, 31), 4_000)
    conso(Date.new(2026, 6, 30), 10_000)
    conso(Date.new(2026, 7, 31), 8_000)
    # Arrivé en octobre, sans mois nommé : il éteint mai puis une partie de juin.
    reglement(Date.new(2026, 10, 15), 7_000)

    f = frise
    expect(kase(f, "bar", 5).etat).to eq(:regle)
    expect(kase(f, "bar", 6)).to have_attributes(etat: :partiel, facture_cents: 10_000, reste_cents: 7_000)
    expect(kase(f, "bar", 7).etat).to eq(:en_attente)
    expect(kase(f, "bar", 8).etat).to eq(:rien)
    expect(kase(f, "bar", 12).etat).to eq(:a_venir)
  end

  it "laisse le mois en cours neutre tant qu'il n'est pas clos" do
    conso(Date.new(2026, 12, 3), 10_000, flow: "meal")

    expect(kase(frise, "meal", 12).etat).to eq(:en_cours)
  end

  it "compte quelques centimes restants comme réglés" do
    conso(Date.new(2026, 4, 30), 6_879)
    reglement(Date.new(2026, 5, 2), 6_878)

    expect(kase(frise, "bar", 4).etat).to eq(:regle)
  end

  it "place une avance sur le mois qui suit la dernière ligne du poste" do
    conso(Date.new(2026, 11, 1), 34_500, flow: "charges")
    reglement(Date.new(2026, 10, 30), 34_500, flow: "charges")
    reglement(Date.new(2026, 11, 30), 34_500, flow: "charges")

    expect(kase(frise, "charges", 11).etat).to eq(:regle)
    expect(kase(frise, "charges", 12)).to have_attributes(etat: :avance, avance_cents: 34_500)
  end

  it "range la cagnotte avec les charges, comme le bloc « À régler »" do
    conso(Date.new(2026, 10, 31), 32_500, flow: "charges")
    conso(Date.new(2026, 10, 31), 2_000, flow: "pot")
    reglement(Date.new(2026, 10, 30), 34_500, flow: "charges")

    f = frise
    expect(f.rangs.map(&:flow)).to eq(["charges"])
    expect(kase(f, "charges", 10)).to have_attributes(etat: :regle, facture_cents: 34_500)
  end

  it "rend les lignes d'un mois avec ce qu'il en reste" do
    payee = conso(Date.new(2026, 6, 10), 3_000, label: "Moinette")
    conso(Date.new(2026, 6, 30), 5_000, label: "Chips")
    reglement(Date.new(2026, 7, 2), 4_000)

    lignes = frise.lignes_du_mois("bar", Date.new(2026, 6, 1))
    expect(lignes.map { |ligne, reste| [ligne.label, reste] }).to eq([["Moinette", 0], ["Chips", 4_000]])
    expect(lignes.first.first.cle).to eq(payee.id)
  end

  it "feuillette les années de la première ligne à aujourd'hui" do
    conso(Date.new(2024, 3, 31), 1_000)

    f = frise(annee: "2025")
    expect(f.annees).to eq([2024, 2025, 2026])
    expect(f.annee).to eq(2025)
    expect([f.annee_precedente, f.annee_suivante]).to eq([2024, 2026])
    expect(frise(annee: "1999").annee).to eq(2026)
  end

  it "n'a aucun rang pour une année sans facturation" do
    conso(Date.new(2024, 3, 31), 1_000)

    expect(frise(annee: 2026).any?).to be(false)
  end
end
