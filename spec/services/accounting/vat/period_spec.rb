require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# La TVA lue dans le grand livre (Michael, 2026-12-22).
RSpec.describe Accounting::Vat::Period do
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let!(:entity) { LegalEntity.create!(name: "Domaine SRL", form: "srl", vat_regime: "subject", vat_number: "BE0508977707") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:clients) { build_general_account(code: "400000", name: "Clients", klass: 4) }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:recuperer) { build_general_account(code: "411000", name: "TVA à récupérer", klass: 4) }
  let!(:payer) { build_general_account(code: "451000", name: "TVA à payer", klass: 4, nature: "liability") }
  let!(:ventes) { build_general_account(code: "705000", name: "Locations", klass: 7, nature: "revenue") }
  let!(:services) { build_general_account(code: "613000", name: "Honoraires", klass: 6, nature: "expense") }
  let!(:marchandises) { build_general_account(code: "601000", name: "Achats", klass: 6, nature: "expense") }
  let!(:materiel) { build_general_account(code: "230000", name: "Matériel", klass: 2) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:client) { ThirdParty.create!(code: "CLI", name: "Client belge", kind: "customer", vat_number: "BE0403170701") }
  let!(:fournisseur) { ThirdParty.create!(code: "FOU", name: "Fournisseur belge", kind: "supplier", vat_number: "BE0403170701") }
  let!(:etranger) { ThirdParty.create!(code: "IRL", name: "Logiciel irlandais", kind: "supplier", vat_number: "IE6388047V") }

  before { travel_to Time.zone.parse("2027-01-10 10:00") }

  # `lines` : { compte => centimes signés (positif = débit) }.
  def post_entry(journal, on, lines, party: nil, label: "Pièce")
    Accounting::PostDocument.new(
      legal_entity: entity, journal: journal, entry_date: on, label: label,
      lines: lines.map do |account, cents|
        { account: account, third_party: (party if account.code.start_with?("40", "44")),
          (cents.positive? ? :debit_cents : :credit_cents) => cents.abs }
      end
    ).run!
  end

  def sale(net, vat, on: Date.new(2026, 11, 3), party: client)
    lines = { clients => net + vat, ventes => -net }
    lines[payer] = -vat unless vat.zero?
    post_entry("sales", on, lines, party: party)
  end

  def purchase(net, vat, on: Date.new(2026, 11, 5), account: services, party: fournisseur)
    lines = { account => net, fournisseurs => -(net + vat) }
    lines[recuperer] = vat unless vat.zero?
    post_entry("purchases", on, lines, party: party)
  end

  def quarter(key) = described_class.new(entity: entity, quarter: Accounting::Vat::Quarter.parse(key))
  def grids(key = "2026-T4") = quarter(key).grids.to_h

  it "range ventes et achats dans leurs grilles, et le solde au grand livre" do
    sale(100_000, 21_000)
    sale(50_000, 3_000)
    purchase(10_000, 2_100)
    purchase(20_000, 1_200, account: marchandises)
    purchase(30_000, 6_300, account: materiel)

    expect(grids).to eq("03" => 100_000, "01" => 50_000, "54" => 24_000, "82" => 10_000, "81" => 20_000, "83" => 30_000, "59" => 9_600)
    expect(quarter("2026-T4").grids.balance_cents).to eq(14_400)
    expect(-Accounting::Balances.new(entity).through(Date.new(2026, 12, 31), only: [recuperer.id, payer.id]).values.sum).to eq(14_400)
  end

  it "ignore le paiement de la TVA et la centralisation" do
    sale(100_000, 21_000)
    post_entry("bank", Date.new(2026, 12, 20), { payer => 21_000, banque => -21_000 })
    post_entry("misc", Date.new(2026, 12, 31), { payer => 5_000, recuperer => -5_000 })

    expect(grids).to eq("03" => 100_000, "54" => 21_000)
  end

  it "compte une correction en opérations diverses" do
    post_entry("misc", Date.new(2026, 12, 1), { recuperer => 2_100, services => -2_100 })

    expect(grids).to eq("82" => -2_100, "59" => 2_100)
    expect(quarter("2026-T4").grids.negative).to eq(["82"])
  end

  it "met les notes de crédit dans leurs grilles" do
    sale(-10_000, -2_100)
    purchase(-5_000, -1_050)

    # Les achats sont nets de leurs notes de crédit, qui se redisent en 85.
    expect(grids).to eq("49" => 10_000, "64" => 2_100, "82" => -5_000, "85" => 5_000, "63" => 1_050)
  end

  it "efface une pièce contre-passée dans le trimestre, régularise une pièce d'avant" do
    Accounting::ReverseEntry.new(journal_entry: sale(100_000, 21_000), entry_date: Date.new(2026, 11, 20)).run!
    Accounting::ReverseEntry.new(journal_entry: purchase(10_000, 2_100, on: Date.new(2026, 8, 1)), entry_date: Date.new(2026, 11, 20)).run!

    expect(grids).to eq("61" => 2_100)
    expect(grids("2026-T3")).to eq("82" => 10_000, "59" => 2_100)
  end

  it "demande le régime d'une vente sans TVA et d'un fournisseur étranger, sans les compter" do
    vente = sale(40_000, 0)
    achat = purchase(10_000, 0, party: etranger)
    expect(quarter("2026-T4").pending.map { |o| o.entry.id }).to contain_exactly(vente.id, achat.id)
    expect(grids).to eq({})

    VatTreatment.create!(journal_entry: vente, treatment: "eu_services")
    VatTreatment.create!(journal_entry: achat, treatment: "eu_services")
    expect(grids).to eq("44" => 40_000, "82" => 10_000, "88" => 10_000, "55" => 2_100, "59" => 2_100)
    expect(quarter("2026-T4").grids.balance_cents).to eq(0)
  end

  it "ne demande rien pour un achat belge sans TVA" do
    purchase(10_000, 0)

    expect(quarter("2026-T4").pending).to be_empty
    expect(grids).to eq("82" => 10_000)
  end

  it "demande le taux quand il ne se déduit pas des montants" do
    sale(100_000, 15_000)

    expect(quarter("2026-T4").pending.sole.needs).to include("taux")
  end

  describe "le dépôt" do
    def file(key, **options) = Accounting::Vat::FileReturn.new(period: quarter(key), **options).run!

    it "fige les grilles ; une pièce en retard va au trimestre suivant" do
      sale(100_000, 21_000, on: Date.new(2026, 8, 1))
      filed = file("2026-T3", declared_cents: 21_001, filed_on: Date.new(2026, 10, 20))
      expect(filed).to have_attributes(declared_cents: 21_001, grids: { "03" => 100_000, "54" => 21_000 })

      purchase(10_000, 2_100, on: Date.new(2026, 9, 1))
      expect(grids("2026-T3")).to eq("03" => 100_000, "54" => 21_000)
      expect(grids("2026-T4")).to eq("82" => 10_000, "59" => 2_100)
      expect(quarter("2026-T4").operations.sole.late).to be(true)

      file("2026-T4")
      expect(grids("2027-T1")).to eq({})
    end

    it "refuse un trimestre en cours, une pièce à préciser ou un dépôt en double" do
      expect { file("2027-T1") }.to raise_error(Accounting::Vat::FileReturn::Refused, /pas fini/)

      vente = sale(40_000, 0)
      expect { file("2026-T4") }.to raise_error(Accounting::Vat::FileReturn::Refused, /Précise/)

      VatTreatment.create!(journal_entry: vente, treatment: "exempt")
      file("2026-T4")
      expect { file("2026-T4") }.to raise_error(Accounting::Vat::FileReturn::Refused, /déjà/)
      expect { file("2026-T3") }.to raise_error(Accounting::Vat::FileReturn::Refused, /plus récent/)
    end
  end

  describe Accounting::Vat::CustomerListing do
    def states = described_class.new(entity: entity, year: 2026).rows.to_h { |row| [row.third_party.code, row.state] }

    it "reprend les clients belges assujettis au-delà de 250 € hors TVA" do
      petit = ThirdParty.create!(code: "PET", name: "Petit", kind: "customer", vat_number: "BE0508977707")
      prive = ThirdParty.create!(code: "PRI", name: "Particulier", kind: "customer")
      francais = ThirdParty.create!(code: "FRA", name: "Français", kind: "customer", vat_number: "FR12345678901")
      sale(100_000, 21_000)
      sale(-20_000, -4_200)
      sale(25_000, 5_250, party: petit)
      sale(90_000, 18_900, party: prive)
      sale(90_000, 18_900, party: francais)

      listing = described_class.new(entity: entity, year: 2026)
      expect(listing.listed.sole).to have_attributes(vat_number: "BE0403170701", base_cents: 80_000, vat_cents: 16_800)
      expect(states).to eq("CLI" => :listed, "PET" => :small, "FRA" => :foreign, "PRI" => :no_number)

      client.update!(vat_exempt: true)
      expect(states["CLI"]).to eq(:exempt)
    end

    it "laisse de côté les ventes hors de Belgique" do
      VatTreatment.create!(journal_entry: sale(90_000, 0), treatment: "exempt")

      expect(states).to eq({})
    end
  end
end
