require "rails_helper"

# La barre de la Comptabilité (Michael, 2026-11-12) : les files en entrées
# directes avec leurs compteurs, les menus pour le reste, les réglages derrière
# l'engrenage.
RSpec.describe "Barre de la Comptabilité", type: :request do
  let(:user) { User.create!(email: "barre-compta@les4sources.be", password: "password123") }

  before { sign_in user }

  def entree(libelle) = subnav_links(:accounting).find { |link| link["label"] == libelle }

  def menu(id) = subnav(:accounting)["entries"].find { |entry| entry["id"] == id }

  it "pose les files en entrées directes, dans l'ordre du circuit, et explique chaque lien" do
    get finance_accounting_path

    directes = subnav(:accounting)["entries"].reject { |entry| entry["entries"] }.pluck("label")
    expect(directes).to eq(["À faire", "Boîte mail", "À affecter", "Achats", "À payer", "Ventes", "Guide de la compta"])
    expect(current_subnav_label(:accounting)).to eq("À faire")
    expect(menu("reglages")).to include("label" => "Réglages de la comptabilité", "icon" => "settings")
    expect(subnav_links(:accounting).reject { |link| link["hint"].present? }).to be_empty
  end

  it "compte ce qui attend dans chaque file, sans afficher de zéro" do
    entity = LegalEntity.create!(name: "Fondation", form: "foundation", vat_regime: "exempt")
    bank = GeneralAccount.create!(code: "550000", name: "Banque", klass: 5, nature: "asset")
    account = CashAccount.create!(name: "Triodos", kind: "bank", legal_entity: entity, general_account: bank)
    2.times { |i| CashEntry.create!(cash_account: account, entry_date: Date.current - i, amount_cents: -1_000, label: "Ligne #{i}") }

    get finance_accounting_path

    expect(entree("À affecter")["count"]).to eq(2)
    expect(entree("Ventes")["count"]).to be_nil
    expect(entree("Boîte mail")["count"]).to be_nil
  end

  it "allume « À affecter » plutôt que le journal sur la file, et le journal ailleurs" do
    get finance_unallocated_cash_entries_path
    expect(entree("À affecter")["current"]).to be(true)
    expect(entree("Journal de trésorerie")["current"]).to be(false)
    expect(menu("banque")["current"]).to be(false)

    get finance_cash_entries_path
    expect(entree("Journal de trésorerie")["current"]).to be(true)
    expect(menu("banque")["current"]).to be(true)
    expect(entree("À affecter")["current"]).to be(false)
  end

  it "range les réglages derrière l'engrenage et les allume" do
    get finance_general_accounts_path

    expect(menu("reglages")["current"]).to be(true)
    expect(entree("Plan comptable")["current"]).to be(true)
  end

  describe "le recensement des écrans" do
    SANS_ENTREE = %w[
      finance/allocation_suggestions
      finance/amount_details
      finance/carrier_statement_lines
      finance/cash_allocations
      finance/journal_lines
      finance/sales_invoice_sources
      finance/stripe_fee_invoices
    ].freeze

    before { Rails.application.eager_load! }

    NavProbe = Class.new do
      include Rails.application.routes.url_helpers
      include AccountingNavHelper
    end

    def recenses
      nav = NavProbe.new
      entrees = nav.accounting_nav_direct + nav.accounting_nav_groups.flat_map(&:last) + [nav.accounting_nav_guide]
      entrees.flat_map(&:last).map { |ecran| ecran.split("#").first }.uniq
    end

    def ecrans_de_comptabilite
      Finance.constants.map { |c| Finance.const_get(c) }
             .select { |k| k.is_a?(Class) && comptabilite_react?(k) }
             .map(&:controller_path)
    end

    # Les écrans React de la Comptabilité (2026-12-22) héritent
    # d'`InertiaController`, pas du socle Comptabilité : c'est leur section
    # d'accès qui les range ici. Ceux de Paramètres (les entités juridiques) ont
    # l'accès, pas la barre.
    def comptabilite_react?(klass)
      klass < InertiaController && klass.access_sections["*"] == :accounting && !klass.include?(SettingsReactScreen)
    end

    it "donne une entrée de barre à chaque écran de comptabilité" do
      expect(ecrans_de_comptabilite - SANS_ENTREE - recenses).to be_empty
    end

    it "ne recense aucun contrôleur qui n'existe plus" do
      expect(recenses - ecrans_de_comptabilite).to be_empty
    end
  end
end
