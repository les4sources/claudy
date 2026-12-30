require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les six écrans de la comptabilité. Ce que ces specs gardent surtout, c'est
# l'absence : aucun écran ne permet de saisir un débit et un crédit à la main.
RSpec.describe "Finances > Comptabilité", type: :request do
  include FinanceBuilders

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:bank) { build_general_account(code: "550000", name: "Banque") }
  let!(:revenue) { build_general_account(code: "700000", name: "Locations", klass: 7, nature: "revenue") }

  before { sign_in user }

  describe "le plan comptable" do
    def codes = inertia.props[:accounts].map { |account| account["code"] }

    it "liste les comptes et filtre par classe" do
      get finance_general_accounts_path
      expect_inertia.to render_component("finance/general_accounts/index")
      expect(codes).to include("550000", "700000")

      get finance_general_accounts_path(klass: 7)
      expect(codes).to eq(["700000"])
      expect(inertia.props[:classes].find { |c| c["current"] }["label"]).to eq("Classe 7")
    end

    # Les comptes de la cuisine (epic #269) n'ont rien de particulier : ce sont
    # des charges de classe 6, listées et imputables comme les autres.
    it "liste les comptes de charge de la cuisine avec les autres charges" do
      build_general_account(code: "600005", name: "Achats cuisine — repas", klass: 6, nature: "expense")

      get finance_general_accounts_path(klass: 6)

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:accounts]).to include(a_hash_including("code" => "600005", "name" => "Achats cuisine — repas"))
      # La même portée que celle des sélecteurs d'imputation d'une dépense.
      expect(GeneralAccount.actives.ordered.map(&:code)).to include("600005")
    end

    describe "ce qui sert encore" do
      include ActiveSupport::Testing::TimeHelpers

      let!(:old) { build_general_account(code: "613100", name: "Ancien honoraire", klass: 6, nature: "expense") }

      before do
        travel_to Date.new(2026, 12, 30)
        build_fiscal_year(entity, year: 2025)
        post_simple_entry(entity: entity, debit_account: bank, credit_account: revenue)
        post_simple_entry(entity: entity, debit_account: bank, credit_account: revenue, entry_date: Date.new(2026, 7, 1))
      end

      def row(account) = inertia.props[:accounts].find { |line| line["code"] == account.code }
      def filter(label) = inertia.props[:filters].find { |item| item["label"] == label }

      it "compte les écritures de l'année choisie et date la dernière" do
        post_simple_entry(entity: entity, debit_account: old, credit_account: bank, entry_date: Date.new(2025, 3, 4))

        get finance_general_accounts_path
        expect(inertia.props[:year]).to eq(2026)
        expect(row(revenue)).to include("entriesCount" => 2, "lastLabel" => "1er juillet 2026")
        expect(row(old)).to include("entriesCount" => 0, "lastLabel" => "4 mars 2025")

        get finance_general_accounts_path(annee: 2025)
        expect(row(old)["entriesCount"]).to eq(1)
        expect(row(revenue)).to include("entriesCount" => 0, "stillUsedBy" => ["écritures après 2025"])
      end

      it "compte une seule fois une écriture à deux lignes sur le même compte" do
        Accounting::PostDocument.new(legal_entity: entity, journal: "misc", entry_date: Date.new(2026, 8, 1), label: "Ventilée",
                                     lines: [{ account: old, debit_cents: 100 }, { account: old, debit_cents: 200 }, { account: bank, credit_cents: 300 }]).run!

        get finance_general_accounts_path
        expect(row(old)["entriesCount"]).to eq(1)
      end

      it "isole les comptes sans écriture, et trie par nombre d'écritures" do
        get finance_general_accounts_path(usage: "unused")
        expect(codes).to include("613100")
        expect(codes).not_to include("550000", "700000")
        expect(filter("Sans écriture en 2026")).to include("current" => true, "count" => codes.size)

        get finance_general_accounts_path(tri: "entries", sens: "desc")
        expect(codes.first(2)).to eq(%w[550000 700000])
      end

      it "désactive un ancien compte et revient à la liste filtrée" do
        list = finance_general_accounts_url(usage: "unused")
        patch activation_finance_general_account_path(old), params: { active: false }, headers: { "HTTP_REFERER" => list }

        expect(response).to redirect_to(list)
        expect(old.reload).not_to be_active
        follow_redirect!
        expect(codes).not_to include("613100")

        patch activation_finance_general_account_path(old), params: { active: true }
        expect(old.reload).to be_active
      end

      it "dit ce qui se sert encore d'un compte" do
        CashAccount.create!(name: "Triodos", kind: "bank", legal_entity: entity, general_account: bank)
        vat = build_general_account(code: "411000", name: "TVA à récupérer", klass: 4, nature: "asset")

        get finance_general_accounts_path
        expect(row(bank)["stillUsedBy"]).to eq(["compte de trésorerie"])
        expect(row(vat)["stillUsedBy"]).to eq(["écritures automatiques de Claudy"])
        expect(row(old)["stillUsedBy"]).to eq([])
      end

      it "reste sur l'année d'avant jusqu'à fin juin" do
        travel_to Date.new(2027, 1, 28)
        get finance_general_accounts_path
        expect(inertia.props[:year]).to eq(2026)
        expect(inertia.props[:years].map { |item| item["label"] }).to eq(%w[2027 2026])
      end
    end

    it "crée un compte" do
      expect {
        post finance_general_accounts_path,
             params: { general_account: { code: "613000", name: "Honoraires", klass: 6, nature: "expense" } }
      }.to change { GeneralAccount.count }.by(1)
    end

    it "marque un compte de prêt à long terme" do
      certificats = build_general_account(code: "174001", name: "Certificat immobilier", klass: 1, nature: "liability")

      get edit_finance_general_account_path(certificats)
      expect(inertia.props[:account]).to include("code" => "174001", "longTerm" => false)

      patch finance_general_account_path(certificats), params: { general_account: { long_term: "1" } }
      expect(certificats.reload.long_term).to be(true)
    end

    it "refuse un code en double plutôt que d'échouer en silence" do
      expect {
        post finance_general_accounts_path,
             params: { general_account: { code: "550000", name: "Doublon", klass: 5, nature: "asset" } }
      }.not_to change { GeneralAccount.count }

      follow_redirect!
      expect(inertia.props[:errors]).to have_key("code")
    end

    it "refuse de supprimer un compte qui porte des écritures" do
      post_simple_entry(entity: entity, debit_account: bank, credit_account: revenue)

      expect {
        delete finance_general_account_path(bank)
      }.not_to change { GeneralAccount.count }
    end
  end

  describe "les exercices" do
    it "les liste et en clôture un" do
      get finance_fiscal_years_path
      expect(inertia.props[:years]).to include(include("entityName" => entity.name))

      post close_finance_fiscal_year_path(fiscal_year)
      expect(fiscal_year.reload).to be_closed
    end
  end

  describe "les entités" do
    it "les liste et en crée une" do
      get finance_legal_entities_path
      expect(response.body).to include(entity.name)

      expect {
        post finance_legal_entities_path,
             params: { legal_entity: { name: "Nouvelle SRL", form: "srl", vat_regime: "subject" } }
      }.to change { LegalEntity.count }.by(1)
    end
  end

  describe "le grand livre" do
    it "affiche les mouvements d'un compte avec son solde progressif" do
      post_simple_entry(entity: entity, debit_account: bank, credit_account: revenue, amount_cents: 12_345)

      get finance_ledger_path(general_account_id: bank.id, from: "2026-01-01", to: "2026-12-31")

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/ledger/index")
      expect(inertia.props[:account]).to include("closingCents" => 12_345)
      expect(inertia.props[:account]["lines"].first).to include("debitCents" => 12_345, "balanceCents" => 12_345)
    end

    it "demande un compte plutôt que de tout déverser" do
      get finance_ledger_path

      expect(inertia.props[:account]).to be_nil
      expect(inertia.props[:accounts].map { |account| account["value"] }).to include(bank.id.to_s)
    end
  end

  describe "la balance" do
    it "montre l'équilibre débit / crédit" do
      post_simple_entry(entity: entity, debit_account: bank, credit_account: revenue, amount_cents: 50_000)

      get finance_trial_balance_path(from: "2026-01-01", to: "2026-12-31")

      expect(response).to have_http_status(:ok)
      expect(inertia.props).to include(balanced: true)
      expect(inertia.props[:totals]).to include("debitCents" => 50_000, "creditCents" => 50_000)
    end
  end

  # L'anti-critère du lot : la double écriture se génère, elle ne se saisit
  # jamais. Aucun contrôleur ne doit créer une écriture.
  it "n'expose aucun chemin de saisie manuelle d'écriture" do
    controllers = Dir[Rails.root.join("app/controllers/**/*.rb")].map { |path| File.read(path) }

    expect(controllers.join).not_to match(/JournalEntry\.(new|create)/)
  end

  describe "sans authentification" do
    it "renvoie vers la connexion" do
      sign_out user

      get finance_accounting_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end
  # Retirer une entité créée par erreur — le cas réel : « Marco & Vespucci »,
  # la SRL de Michael, n'a rien à faire dans la compta des 4 Sources.
  #
  # Le garde-fou n'est pas dans le bouton, il est dans le modèle : une entité
  # qui porte un exercice, un compte ou une écriture ne peut pas partir, et le
  # refus est motivé plutôt que silencieux.
  describe "supprimer une entité" do
    it "retire une entité qui ne porte rien" do
      seule = LegalEntity.create!(name: "Créée par erreur", form: "srl", vat_regime: "exempt")

      expect { delete finance_legal_entity_path(seule) }.to change(LegalEntity, :count).by(-1)
      expect(flash[:notice]).to include("supprimée")
    end

    it "refuse tant qu'un exercice y est rattaché, et le dit" do
      expect { delete finance_legal_entity_path(entity) }.not_to change(LegalEntity, :count)

      expect(flash[:alert]).to include("exercices")
    end

    it "offre le bouton sur l'écran, faute de quoi la route est injoignable" do
      get finance_legal_entities_path

      row = inertia.props[:entities].find { |props| props["id"] == entity.id }
      expect(row["urls"]["destroy"]).to eq(finance_legal_entity_path(entity))
    end

    # L'ordre imposé : l'exercice vide d'abord, l'entité ensuite.
    it "laisse partir l'entité une fois son exercice vide retiré" do
      delete finance_fiscal_year_path(fiscal_year)

      expect { delete finance_legal_entity_path(entity) }.to change(LegalEntity, :count).by(-1)
    end

    it "garde un exercice qui porte des écritures" do
      post_simple_entry(entity: entity, debit_account: bank, credit_account: revenue)

      expect { delete finance_fiscal_year_path(fiscal_year) }.not_to change(FiscalYear, :count)
      expect(flash[:alert]).to include("écritures")
    end

    # Un arrêté ne se défait pas d'un clic : le bouton n'existe pas sur un
    # exercice clôturé.
    it "ne propose pas la suppression d'un exercice clôturé" do
      fiscal_year.update!(status: "closed")

      get finance_fiscal_years_path

      expect(inertia.props[:years].find { |year| year["id"] == fiscal_year.id }["urls"]["destroy"]).to be_nil
    end
  end
end
