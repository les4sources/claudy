require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Opérations diverses et TVA dans le connecteur (Michael, 2026-12-22).
RSpec.describe Mcp::Server, "finances : opérations diverses et TVA" do
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year_2026) { build_fiscal_year(entity, year: 2026) }
  let!(:year_2027) { build_fiscal_year(entity, year: 2027) }
  let!(:reporter) { build_general_account(code: "490000", name: "Charges à reporter", klass: 4) }
  let!(:assurance) { build_general_account(code: "614000", name: "Assurances", klass: 6, nature: "expense") }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:assureur) { ThirdParty.create!(code: "ASSUR", name: "Assureur du Bocq", kind: "supplier") }
  let!(:pole) { Team.create!(name: "Accueil") }

  let(:user) { User.create!(email: "chloe@example.com", password: "secret123456") }
  let(:server) { described_class.new(user: user) }

  let(:report) do
    { "motif" => "Prime couvrant 2027", "entite" => "Fondation", "date" => "2026-12-31", "libelle" => "Charges à reporter, assurance",
      "lignes" => [{ "compte" => "490000", "debit" => "600,50" }, { "compte" => "614000", "credit" => "600,50", "pole" => "Accueil" }] }
  end

  before { travel_to Time.zone.parse("2027-01-10 10:00") }

  def outil(name, arguments)
    server.handle({ "jsonrpc" => "2.0", "id" => 1, "method" => "tools/call",
                    "params" => { "name" => name, "arguments" => arguments } })[:result]
  end

  def texte(result) = result[:content].first[:text]
  def code(result) = texte(result)[/confirmation: "([^"]+)"/, 1]

  def confirme(name, arguments)
    apercu = outil(name, arguments)
    expect(apercu[:isError]).to be(false), texte(apercu)
    resultat = outil(name, arguments.merge("confirmation" => code(apercu)))
    expect(resultat[:isError]).to be(false), texte(resultat)
    texte(resultat)
  end

  def refus(arguments)
    resultat = outil("operation_diverse", arguments)
    expect(resultat[:isError]).to be(true)
    texte(resultat)
  end

  it "montre l'opération sans l'écrire, puis la passe une seule fois" do
    apercu = outil("operation_diverse", report)
    expect(texte(apercu)).to include("490000 Charges à reporter", "débit 600,50 €", "pôle Accueil", "Le résultat 2026 augmente de 600,50 €")
    expect([ManualEntry.count, JournalEntry.count]).to eq([0, 0])

    confirmation = { "confirmation" => code(apercu) }
    expect(outil("operation_diverse", report.merge(confirmation))[:isError]).to be(false)
    rejoue = outil("operation_diverse", report.merge(confirmation))
    expect(rejoue[:isError]).to be(true)
    expect(texte(rejoue)).to include("est-ce un doublon")

    operation = ManualEntry.sole
    expect(operation).to have_attributes(user: user, reason: "Prime couvrant 2027", legal_entity: entity)
    expect(operation.journal_entry.whodunnit).to eq("claude:chloe@example.com — Prime couvrant 2027")
    expect(operation.journal_entry.journal_lines.find_by(general_account: assurance)).to have_attributes(credit_cents: 60_050, team: pole)
  end

  it "passe l'opération avec son extourne au 1er janvier" do
    expect(confirme("operation_diverse", report.merge("extourner" => true))).to include("2027-01-01")

    operation, extourne = ManualEntry.order(:id).to_a
    expect(extourne).to have_attributes(entry_date: Date.new(2027, 1, 1), extourne_of: operation.journal_entry)
    expect(texte(outil("operations_diverses", { "du" => "2026-01-01" }))).to include("extournée par l'opération ##{extourne.id}")
    expect(refus("geste" => "extourner", "operation" => operation.id, "motif" => "Encore")).to include("déjà extournée")
  end

  it "extourne ou contre-passe une opération existante" do
    confirme("operation_diverse", report)
    operation = ManualEntry.sole
    confirme("operation_diverse", { "geste" => "extourner", "operation" => "##{operation.id}", "motif" => "Année suivante" })
    extourne = ManualEntry.last
    confirme("operation_diverse", { "geste" => "contre_passer", "operation" => extourne.id, "motif" => "Mauvais montant" })
    expect(extourne.reload).to be_reversed

    detail = texte(outil("operations_diverses", { "operation" => extourne.id }))
    expect(detail).to include("CONTRE-PASSÉE", "490000 Charges à reporter")
  end

  it "dit tout ce qui ne va pas, ligne par ligne" do
    build_cash_account(entity, banque)
    lignes = [{ "compte" => "550000", "debit" => "10" }, { "compte" => "614000", "credit" => "10" }]
    expect(refus(report.merge("lignes" => lignes, "libelle" => ""))).to include("Donne un libellé", "Ligne 1 : 550000 est un compte de trésorerie")
    expect(refus(report.except("motif"))).to include("motif")
    expect(refus(report.merge("date" => "2030-01-01"))).to include("Aucun exercice")
    expect(refus(report.merge("lignes" => [{ "compte" => "490000", "debit" => "10" }, { "compte" => "614000", "credit" => "9" }]))).to include("pas équilibrée")
    expect(refus(report.merge("lignes" => [{ "compte" => "490000" }, { "compte" => "614000", "credit" => "9" }]))).to include("Ligne 1")
    expect(refus(report.merge("lignes" => [{ "compte" => "490000", "debit" => "-10" }, { "compte" => "614000", "credit" => "-10" }]))).to include("sans signe")
    expect(ManualEntry.count).to eq(0)
  end

  it "prévient d'une ligne fournisseur sans tiers" do
    lignes = [{ "compte" => "614000", "debit" => "10" }, { "compte" => "440000", "credit" => "10" }]
    expect(texte(outil("operation_diverse", report.merge("lignes" => lignes)))).to include("440000 sans tiers")

    lignes.last["tiers"] = "ASSUR"
    apercu = texte(outil("operation_diverse", report.merge("lignes" => lignes)))
    expect(apercu).to include("Assureur du Bocq")
    expect(apercu).not_to include("sans tiers")
  end

  it "propose l'extourne des régularisations de l'à-nouveau" do
    post_simple_entry(entity: entity, debit_account: reporter, credit_account: fournisseurs, amount_cents: 12_000,
                      journal: "opening", entry_date: Date.new(2027, 1, 1))

    sortie = texte(outil("operations_diverses", { "regularisations" => true, "du" => "2027-01-01" }))
    expect(sortie).to include("à dater du 2027-01-01", "490000 Charges à reporter · crédit 120,00 €", "Contrepartie à donner : débit 120,00 €")
    expect(texte(outil("operations_diverses", { "regularisations" => true, "du" => "2026-01-01" }))).to include("aucun compte")
  end

  describe "la TVA" do
    let(:srl) { LegalEntity.create!(name: "Domaine SRL", form: "srl", vat_regime: "subject") }

    it "dit quand rien n'est assujetti" do
      expect(texte(outil("tva", {}))).to include("Aucune entité")
      expect(texte(outil("tva", { "entite" => "Fondation" }))).to include("n'est pas assujettie")
    end

    it "lit l'année, un trimestre et le listing" do
      build_fiscal_year(srl, year: 2026)
      clients = build_general_account(code: "400000", name: "Clients", klass: 4)
      payer = build_general_account(code: "451000", name: "TVA à payer", klass: 4, nature: "liability")
      ventes = build_general_account(code: "705000", name: "Locations", klass: 7, nature: "revenue")
      client = ThirdParty.create!(code: "CLI", name: "Client belge", kind: "customer", vat_number: "BE0403170701")
      [[100_000, 21_000], [40_000, 0]].each do |net, vat|
        lines = [{ account: clients, third_party: client, debit_cents: net + vat }, { account: ventes, credit_cents: net }]
        lines << { account: payer, credit_cents: vat } if vat.positive?
        Accounting::PostDocument.new(legal_entity: srl, journal: "sales", entry_date: Date.new(2026, 11, 3), label: "Vente", lines: lines).run!
      end

      expect(texte(outil("tva", { "annee" => 2026 }))).to include("4e trimestre 2026", "à payer 210,00 € (grille 71)", "1 pièce(s) à préciser", "2027-01-25")
      expect(texte(outil("tva", { "annee" => 2026, "trimestre" => 4 }))).to include("[03]", "[54]", "À préciser", "Vente sans TVA", "grilles 03, 54")
      expect(texte(outil("tva", { "annee" => 2026, "listing" => true }))).to include("Client belge · BE0403170701", "À reprendre : 1 client(s) · hors TVA 1000,00 €", "1 vente(s) attendent")
    end
  end
end
