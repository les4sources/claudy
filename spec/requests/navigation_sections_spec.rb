require "rails_helper"

# La scission Finances / Comptabilité (Michael, 2026-08-19).
#
# Ce que ces specs gardent, c'est la FRONTIÈRE. Un écran de comptabilité
# générale qui réapparaît dans la barre des sourciers ne casse rien : il se
# contente de rendre l'application illisible pour quelqu'un qui venait lire sa
# consommation de bar. C'est exactement le genre de régression qu'on ne voit
# pas passer — d'où le verrou ici plutôt qu'à l'œil.
RSpec.describe "Sections de navigation", type: :request do
  let(:user) { User.create!(email: "nav@les4sources.be", password: "password123") }

  before { sign_in user }

  def subnav(section)
    Nokogiri::HTML(response.body).at_css("#subnav-#{section}")&.text.to_s
  end

  # Les libellés qui n'appartiennent qu'à une seule des deux barres.
  SOURCIER = ["Fiches papier", "Décomptes", "Charges récurrentes"].freeze
  COMPTABLE = ["Grand livre", "Contrôle croisé", "Balance", "CODA"].freeze

  describe "la section Finances" do
    it "ne montre que les onglets du quotidien d'un sourcier" do
      get finance_accounts_path

      expect(response).to have_http_status(:ok)
      SOURCIER.each { |onglet| expect(subnav("finance")).to include(onglet) }
      COMPTABLE.each { |onglet| expect(subnav("finance")).not_to include(onglet) }
    end

    it "garde les décomptes chez les sourciers" do
      get finance_statements_path

      expect(subnav("finance")).to include("Fiches papier")
      expect(subnav("finance")).not_to include("Grand livre")
    end
  end

  describe "la section Comptabilité" do
    it "porte les écrans de tenue des journaux, et pas ceux des sourciers" do
      get finance_accounting_path

      expect(response).to have_http_status(:ok)
      COMPTABLE.each { |onglet| expect(subnav("accounting")).to include(onglet) }
      SOURCIER.each { |onglet| expect(subnav("accounting")).not_to include(onglet) }
    end

    # La trésorerie est l'écran le plus fréquenté de la section : si un seul
    # contrôleur devait retomber du mauvais côté, ce serait visible ici.
    it "vaut pour la trésorerie comme pour le tableau de bord" do
      get finance_cash_entries_path

      expect(subnav("accounting")).to include("Grand livre")
      expect(subnav("accounting")).not_to include("Décomptes")
    end
  end

  # Les deux entrées primaires coexistent : c'est ce qui rend la comptabilité
  # atteignable maintenant qu'elle n'est plus un onglet de Finances.
  it "propose les deux entrées primaires depuis n'importe quel écran" do
    get finance_accounts_path

    expect(response.body).to include(">Comptes<").and include(">Comptabilité<")
  end
end

# Le navbar dit ce que chaque barre CONTIENT ; les socles disent quelle barre
# s'allume sur quel écran. Les specs ci-dessus ne couvrent que quatre écrans :
# ce recensement-ci couvre les vingt-quatre, et oblige tout nouveau contrôleur
# à choisir son camp explicitement plutôt qu'à hériter du camp par défaut.
RSpec.describe "Appartenance des contrôleurs Finance::", type: :model do
  # La comptabilité générale, écran par écran. Ajouter un contrôleur ici est
  # une décision : « la trésorière, pas les habitants ».
  COMPTABILITE = %w[
    accountant_exports accounting allocation_rules allocation_suggestions analytic_balance annual_accounts budgets
    carrier_statement_lines carrier_statements
    cash_accounts cash_allocations cash_counts cash_entries cash_motifs cash_reallocations cash_sheet coda_imports
    collection_cost compliance_deadlines compliance_obligations
    consignment_reports cross_check expense_reports fiscal_years fixed_assets guide
    general_accounts ledger liabilities mail_messages monthly_close payables purchase_invoices
    recurring_expenses revenue_share_agreements
    revenue_share_statements sales_invoices stripe stripe_category_mappings stripe_fee_invoices
    third_parties third_party_balance treasury trial_balance
  ].freeze

  # Les réglages de la compta qui vivent dans Paramètres (Michael, 2026-10-30) :
  # même accès que la Comptabilité (`access_section :accounting`), mais la
  # barre et le fil d'Ariane de Paramètres. Ils héritent donc du socle
  # authentifié, pas de celui de la Comptabilité.
  PARAMETRES = %w[legal_entities].freeze

  # La Situation financière (Michael, 2026-11-12) : la lecture des Sourciers,
  # sortie de la Comptabilité. Ni socle Comptabilité ni socle Finances : sa
  # propre section, `:situation`.
  SITUATION = %w[situation].freeze

  # Les écrans React de la Comptabilité (2026-12-22) : même accès, mais le
  # socle `InertiaController` (la page est rendue par React).
  COMPTABILITE_REACT = %w[bank_reconciliations journal_entries journals letterings manual_entries vat_listings vat_returns].freeze

  # Les écrans React des Comptes des habitants (2026-12-26) : même accès que le
  # socle Finances, sur `InertiaController`.
  COMPTES_REACT = %w[accounts batch_cooking_sessions catalog households recurring_charges].freeze

  # Troisième camp, et il faut le nommer pour qu'il reste un choix : les canaux
  # à JETON. Ils ne demandent pas de connexion — c'est le lien signé de l'email
  # qui fait foi — donc ils n'héritent d'aucun des deux socles (patron :
  # `Kitchen::ValidationsController`). Ajouter un contrôleur ici est une
  # décision de sécurité, pas une commodité : il sera accessible sans compte.
  CANAUX_JETON = %w[purchase_invoice_validations].freeze

  before { Rails.application.eager_load! }

  def controleurs
    jetons = CANAUX_JETON.map { |n| "Finance::#{n.camelize}Controller" }

    Finance.constants.map { |c| Finance.const_get(c) }
           .select { |k| k.is_a?(Class) && k < ActionController::Base }
           .reject { |k| k.name.end_with?("BaseController") }
           .reject { |k| jetons.include?(k.name) }
  end

  it "range chaque écran de comptabilité sous le socle Comptabilité" do
    attendus = COMPTABILITE.map { |n| "Finance::#{n.camelize}Controller" }.sort
    classes = controleurs.select { |k| k < Finance::AccountingBaseController }

    expect(classes.map(&:name).sort).to eq(attendus)
  end

  it "range les réglages de la compta dans Paramètres, avec l'accès de la Comptabilité" do
    classes = PARAMETRES.map { |n| "Finance::#{n.camelize}Controller".constantize }

    expect(classes).to all(be < ::BaseController)
    classes.each do |klass|
      expect(klass).not_to be < Finance::AccountingBaseController
      expect(klass.access_sections["*"]).to eq(:accounting)
    end
  end

  it "range la Situation financière à part, dans sa propre section" do
    classes = SITUATION.map { |n| "Finance::#{n.camelize}Controller".constantize }

    expect(classes).to all(be < ::BaseController)
    classes.each do |klass|
      expect(klass).not_to be < Finance::AccountingBaseController
      expect(klass.access_sections["*"]).to eq(:situation)
    end
  end

  it "range les écrans React de la Comptabilité sous l'accès de la Comptabilité" do
    classes = COMPTABILITE_REACT.map { |n| "Finance::#{n.camelize}Controller".constantize }

    expect(classes).to all(be < ::InertiaController)
    classes.each { |klass| expect(klass.access_sections["*"]).to eq(:accounting) }
  end

  it "range les écrans React des Comptes sous l'accès des Comptes" do
    classes = COMPTES_REACT.map { |n| "Finance::#{n.camelize}Controller".constantize }

    expect(classes).to all(be < ::InertiaController)
    classes.each { |klass| expect(klass.access_sections["*"]).to eq(:accounts) }
  end

  it "laisse tous les autres écrans aux sourciers" do
    a_part = (PARAMETRES + SITUATION + COMPTABILITE_REACT + COMPTES_REACT).map { |n| "Finance::#{n.camelize}Controller" }
    autres = controleurs.reject { |k| k < Finance::AccountingBaseController || a_part.include?(k.name) }

    expect(autres).to all(be < Finance::BaseController)
    expect(autres.map(&:name)).to include("Finance::StatementsController",
                                          "Finance::PaperSheetsController")
  end

  # `::BaseController` est le socle authentifié dont héritent les DEUX sections.
  # Tout ce qui ne passe pas par lui est accessible sans compte.
  it "n'ouvre sans connexion que les canaux à jeton recensés" do
    ouverts = Finance.constants.map { |c| Finance.const_get(c) }
                     .select { |k| k.is_a?(Class) && k < ActionController::Base }
                     .reject { |k| k.name.end_with?("BaseController") }
                     .reject { |k| k < ::BaseController }

    attendus = CANAUX_JETON.map { |n| "Finance::#{n.camelize}Controller" }.sort

    expect(ouverts.map(&:name).sort).to eq(attendus)
  end
end
