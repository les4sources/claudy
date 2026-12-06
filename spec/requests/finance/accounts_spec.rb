require "rails_helper"

# Issue #155 — écrans Finances > Comptes.
RSpec.describe "Finances > Comptes", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:household) { Household.create!(name: "Famille Chevêche", kind: "resident") }

  before { sign_in user }

  def create_account(attrs = {})
    MemberAccount.create!({ kind: "entity", name: "Semisto" }.merge(attrs))
  end

  describe "GET /finance/accounts" do
    it "liste les comptes avec leur solde, du plus débiteur au moins" do
      poor = create_account(name: "Low tech")
      rich = create_account(name: "Semisto")
      rich.account_entries.create!(entry_date: Date.current, amount_cents: 12_000, label: "Bar")
      poor.account_entries.create!(entry_date: Date.current, amount_cents: -500, label: "Règlement")

      get finance_accounts_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Comptes courants")
      expect(response.body).to include("Semisto", "Low tech")
      expect(response.body.index("Semisto")).to be < response.body.rindex("Low tech")
    end

    it "affiche l'entrée primaire Comptes et sa sous-navigation" do
      get finance_accounts_path

      expect(response.body).to include(">Comptes<")
      expect(response.body).to include(finance_accounts_path)
    end

    it "filtre les comptes inactifs" do
      create_account(name: "Semisto")
      create_account(name: "Ancien compte", active: false)

      get finance_accounts_path
      expect(response.body).not_to include("Ancien compte")

      get finance_accounts_path(filter: "inactive")
      expect(response.body).to include("Ancien compte")
      expect(response.body).not_to include(">Semisto<")

      get finance_accounts_path(filter: "all")
      expect(response.body).to include("Ancien compte", "Semisto")
    end

    it "reste lisible quand le compte est ancré sur une personne désactivée" do
      human = Human.create!(name: "Ada Lovelace", status: "active")
      account = create_account(kind: "human", name: "Ada Lovelace", human_id: human.id)
      account.account_entries.create!(entry_date: Date.current, amount_cents: 2_400, label: "Bar")
      human.update_column(:status, "inactive")

      get finance_accounts_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Ada Lovelace")
      expect(response.body).to include("24,00")
    end
  end

  describe "GET /finance/accounts/:id" do
    it "affiche le grand livre, le solde et le solde d'ouverture" do
      account = create_account(opening_balance_cents: 5_000, opening_balance_on: Date.new(2024, 1, 1))
      account.account_entries.create!(entry_date: Date.new(2024, 2, 1), amount_cents: 1_250, label: "Bières")
      account.account_entries.create!(entry_date: Date.new(2024, 3, 1), amount_cents: -3_000, label: "Règlement")

      get finance_account_path(account)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Bières", "Règlement")
      expect(response.body).to include("32,50")            # solde : 50 + 12,50 − 30
      # L'apostrophe est échappée en HTML.
      expect(response.body).to include("Solde d&#39;ouverture au 1 janvier 2024 : 50,00")
    end

    it "marque les écritures verrouillées et n'offre pas de suppression" do
      account = create_account
      # Un VRAI décompte : depuis #160, la colonne porte une clé étrangère.
      statement = AccountStatement.create!(member_account: account, period_month: Date.current)
      account.account_entries.create!(entry_date: Date.current, amount_cents: 1_000,
                                      label: "Verrouillée", account_statement_id: statement.id)

      get finance_account_path(account)

      expect(response.body).to include("verrouillée")
      expect(response.body).to include("🔒")
    end

    it "reste lisible pour un compte ancré sur une personne désactivée" do
      human = Human.create!(name: "Ada Lovelace", status: "active")
      account = create_account(kind: "human", name: "Ada Lovelace", human_id: human.id)
      human.update_column(:status, "inactive")

      get finance_account_path(account)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Ada Lovelace")
    end
  end

  describe "création et édition" do
    it "crée un compte de ménage et lui attribue un code" do
      expect {
        post finance_accounts_path, params: {
          member_account: { kind: "household", household_id: household.id, name: "Famille Chevêche",
                            opening_balance_euros: "12,50", active: "1" }
        }
      }.to change(MemberAccount, :count).by(1)

      account = MemberAccount.last
      expect(account.code).to match(/\ASRC-\d{4}\z/)
      expect(account.opening_balance_cents).to eq(1_250)
      expect(response).to redirect_to(finance_account_path(account))
    end

    it "ignore l'ancre qui ne correspond pas au type choisi" do
      human = Human.create!(name: "Ada Lovelace", status: "active")

      post finance_accounts_path, params: {
        member_account: { kind: "entity", name: "Semisto", household_id: household.id, human_id: human.id }
      }

      account = MemberAccount.last
      expect(account.household_id).to be_nil
      expect(account.human_id).to be_nil
    end

    it "refuse un compte de ménage sans ménage" do
      expect {
        post finance_accounts_path, params: { member_account: { kind: "household", name: "Bancal" } }
      }.not_to change(MemberAccount, :count)

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "met à jour un compte" do
      account = create_account

      patch finance_account_path(account), params: {
        member_account: { kind: "entity", name: "Semisto ASBL", active: "0" }
      }

      expect(account.reload.name).to eq("Semisto ASBL")
      expect(account.active).to be(false)
    end

    it "retire un compte actif de la fiche du bar" do
      account = create_account

      get edit_finance_account_path(account)
      expect(response.body).to include("Colonne sur la fiche du bar")

      patch finance_account_path(account), params: {
        member_account: { kind: "entity", name: "Semisto", active: "1", on_bar_sheet: "0" }
      }

      expect(account.reload.active).to be(true)
      expect(account.on_bar_sheet).to be(false)
    end

    it "propose aussi une personne inactive dans le champ Personne, sans les fiches supprimées" do
      Human.create!(name: "Manon", status: "inactive")
      Human.create!(name: "Ada Lovelace", status: "active")
      Human.create!(name: "Fiche effacée", status: "inactive").soft_delete!
      account = create_account

      get edit_finance_account_path(account)

      expect(response.body).to include("Manon (inactif·ve)")
      expect(response.body).to include(">Ada Lovelace<")
      expect(response.body).not_to include("Fiche effacée")
    end

    it "rattache un compte à une personne inactive et la relit ensuite" do
      manon = Human.create!(name: "Manon", email: "manon@example.org", status: "inactive")
      account = create_account

      patch finance_account_path(account), params: {
        member_account: { kind: "human", human_id: manon.id, name: "Manon" }
      }

      expect(account.reload.human_id).to eq(manon.id)
      expect(account.human).to eq(manon)
      expect(account.human.email).to eq("manon@example.org")
    end
  end

  describe "écritures manuelles" do
    let(:account) { create_account }

    it "ajoute une écriture positive puis une négative" do
      post finance_account_entries_path(account), params: {
        account_entry: { entry_date: Date.current.to_s, label: "Bières", flow: "bar", amount: "12,50" }
      }
      post finance_account_entries_path(account), params: {
        account_entry: { entry_date: Date.current.to_s, label: "Règlement", amount: "-30" }
      }

      expect(account.reload.balance_cents).to eq(1_250 - 3_000)
    end

    it "refuse une écriture à zéro avec un message" do
      expect {
        post finance_account_entries_path(account), params: {
          account_entry: { entry_date: Date.current.to_s, label: "Vide", amount: "0" }
        }
      }.not_to change(AccountEntry, :count)

      expect(flash[:alert]).to be_present
    end

    it "supprime une écriture libre" do
      entry = account.account_entries.create!(entry_date: Date.current, amount_cents: 1_000, label: "Bar")

      delete finance_account_entry_path(account, entry)

      expect(account.reload.balance_cents).to eq(0)
      expect(flash[:notice]).to be_present
    end

    it "refuse la suppression d'une écriture verrouillée, avec un message clair" do
      statement = AccountStatement.create!(member_account: account, period_month: Date.current)
      entry = account.account_entries.create!(entry_date: Date.current, amount_cents: 1_000,
                                              label: "Bar", account_statement_id: statement.id)

      delete finance_account_entry_path(account, entry)

      expect(response).to redirect_to(finance_account_path(account))
      expect(flash[:alert]).to include("décompte émis")
      expect(account.reload.balance_cents).to eq(1_000)
    end
  end

  # La frise de l'année (Michael, 2026-12-06) : une case par poste et par mois.
  describe "la frise de l'année" do
    include ActiveSupport::Testing::TimeHelpers
    def frise = Nokogiri::HTML(response.body).at_css("#frise")

    it "montre chaque poste mois par mois, chaque case menant au détail du mois" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: 8_842,
                                      label: "Moinette", flow: "bar")

      travel_to Date.new(2026, 12, 6) do
        get finance_account_path(account)
      end

      expect(frise.text).to include("L'année 2026, mois par mois").and include("Bar")
      lien = frise.at_css("a[href='#{mois_finance_account_path(account, flow: "bar", mois: "2026-07")}']")
      expect(lien["aria-label"]).to eq("Bar, juillet 2026 : En attente, reste 88,42 €")
    end

    it "reste affichée sur un compte à jour" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 3, 31), amount_cents: 5_000, label: "Conso", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 4, 2), amount_cents: -5_000, label: "Virement",
                                      kind: "settlement", flow: "bar")

      travel_to Date.new(2026, 12, 6) do
        get finance_account_path(account)
      end

      expect(frise.at_css("a[aria-label^='Bar, mars 2026 : Réglé']")).to be_present
    end

    it "feuillette l'année précédente" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2025, 9, 30), amount_cents: 1_000, label: "Conso", flow: "bar")

      travel_to Date.new(2026, 12, 6) do
        get finance_account_path(account, annee: 2025)
      end

      expect(frise.text).to include("L'année 2025")
      expect(frise.at_css("a[href*='annee=2026']")).to be_present
    end

    it "ouvre le détail d'un mois avec ce qu'il reste de chaque ligne" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 6, 10), amount_cents: 3_000, label: "Moinette", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 6, 30), amount_cents: 5_000, label: "Chips", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 7, 2), amount_cents: -4_000, label: "Virement",
                                      kind: "settlement", flow: "bar")

      get mois_finance_account_path(account, flow: "bar", mois: "2026-06")

      expect(response).to have_http_status(:ok)
      lignes = Nokogiri::HTML(response.body).css("tbody tr").map { |tr| tr.css("td").map { |td| td.text.squish } }
      expect(lignes).to eq([["10/06/2026", "Moinette", "30,00 €", "✓ réglé"], ["30/06/2026", "Chips", "50,00 €", "40,00 €"]])
      expect(response.body).to include("Réglé en partie")
    end

    it "renvoie sur la fiche pour un mois sans facturation" do
      account = create_account(name: "Béné", kind: "household", household: household)

      get mois_finance_account_path(account, flow: "bar", mois: "2026-06")

      expect(response).to redirect_to(finance_account_path(account))
    end
  end

  describe "le callout des paiements dûs" do
    # La table des écritures, en bas de page, porte les mêmes libellés :
    # une assertion sur la page entière passerait sans que le callout existe.
    def callout = Nokogiri::HTML(response.body).at_css("#outstanding")&.text.to_s
    # Par POSTE, plus par mois : c'est la maille dans laquelle un foyer pense sa
    # dette et fait ses virements (Michael, 2026-09-20).
    it "décompose le solde poste par poste au lieu de l'afficher nu" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 1, 31), amount_cents: 17_000,
                                    label: "Charges habitants", flow: "charges")
      account.account_entries.create!(entry_date: Date.new(2026, 6, 27), amount_cents: 2_500,
                                    label: "Batchcooking", flow: "meal")

      get finance_account_path(account)

      expect(callout).to include("À régler")
      expect(callout).to include("Charges").and include("Repas")
      # Le total du callout est le solde : les deux nombres de la page doivent
      # tomber pareil, sinon la décomposition dit le contraire du solde.
      expect(callout).to include("195,00")
      # Le détail d'un poste s'ouvre en fenêtre — il n'est pas déroulé ici.
      expect(response.body).to include(poste_finance_account_path(account, flow: "charges"))
    end

    it "ne montre que ce qui reste après imputation des règlements" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 1, 31), amount_cents: 17_000,
                                    label: "Charges de janvier", flow: "charges")
      account.account_entries.create!(entry_date: Date.new(2026, 3, 31), amount_cents: 5_000,
                                    label: "Conso bar", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 2, 5), amount_cents: -17_000,
                                    label: "Virement", kind: "settlement", flow: "charges")

      get finance_account_path(account)

      expect(callout).to include("Bar").and include("50,00")
      expect(callout).not_to include("Charges")
    end

    # Le règlement d'un poste ne touche pas aux autres : c'est toute la raison
    # d'être du lettrage par poste.
    it "n'éteint pas le bar avec un virement de charges" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 1, 31), amount_cents: 5_000,
                                    label: "Conso bar", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 2, 28), amount_cents: 17_000,
                                    label: "Charges de février", flow: "charges")
      account.account_entries.create!(entry_date: Date.new(2026, 2, 28), amount_cents: -17_000,
                                    label: "Virement", kind: "settlement", flow: "charges")

      get finance_account_path(account)

      expect(callout).to include("Bar").and include("50,00")
      expect(callout).not_to include("Charges")
    end

    it "ouvre le détail d'un poste en fenêtre" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 3, 31), amount_cents: 5_000,
                                    label: "Conso bar", flow: "bar")

      get poste_finance_account_path(account, flow: "bar")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Conso bar").and include("Bar — 50,00")
    end

    it "range les lignes du poste par mois, chacun avec son sous-total" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 4, 30), amount_cents: 800,
                                    label: "Pizza Party", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 5, 31), amount_cents: 212,
                                    label: "Moinette", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 5, 31), amount_cents: 220,
                                    label: "Holy IPA", flow: "bar")

      get poste_finance_account_path(account, flow: "bar")

      mois = Nokogiri::HTML(response.body).css("th[scope=rowgroup]").map { |th| th.parent.css("th, td").map { |cell| cell.text.squish } }
      expect(mois).to eq([["Avril 2026", "8,00 €"], ["Mai 2026", "4,32 €"]])
    end

    it "renvoie sur la fiche quand le poste demandé n'a plus rien à régler" do
      account = create_account(name: "Béné", kind: "household", household: household)

      get poste_finance_account_path(account, flow: "bar")

      expect(response).to redirect_to(finance_account_path(account))
    end

    it "se tait quand le compte est à zéro" do
      account = create_account(name: "Semisto")

      get finance_account_path(account)

      expect(callout).not_to include("À régler")
    end

    it "annonce une avance plutôt qu'une dette quand le compte est créditeur" do
      account = create_account(name: "Semisto")
      account.account_entries.create!(entry_date: Date.current, amount_cents: -4_000, label: "Provision")

      get finance_account_path(account)

      expect(callout).to include("Rien à régler")
      expect(callout).to include("en avance sur ses consommations")
    end
  end

    describe "le grand livre replié" do
      def livre = Nokogiri::HTML(response.body).css("table").last&.text.to_s

      it "montre une ligne par canal et par mois plutôt qu'une par bière" do
        account = create_account(name: "Béné", kind: "household", household: household)
        3.times { |i| account.account_entries.create!(entry_date: Date.new(2026, 7, 3 + i), amount_cents: 400, flow: "bar", label: "Moinette") }
        account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: 35_000, flow: "charges", label: "Loyer")

        get finance_account_path(account)

        expect(livre).to include("Juillet 2026")
        expect(livre).to include("12,00")   # le total du bar, pas 3 × 4,00
        expect(livre).to include("Loyer")   # seule sur son canal : affichée telle quelle
      end

      # Un virement fondu dans un total mensuel devient introuvable.
      it "laisse chaque règlement sur sa propre ligne, à sa date" do
        account = create_account(name: "Béné", kind: "household", household: household)
        account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: -35_000, flow: "other", label: "Règlement — Virement")
        account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: -5_972, flow: "other", label: "Règlement — Virement")

        get finance_account_path(account)

        expect(response.body.scan("Règlement — Virement").size).to eq(2)
        expect(livre).to include("350,00").and include("59,72")
      end

      # Le détail reste atteignable : c'est là que vit la suppression d'une
      # écriture, et la vérification d'une ligne contestée.
      it "garde le détail de chaque groupe dans la page, replié" do
        account = create_account(name: "Béné", kind: "household", household: household)
        account.account_entries.create!(entry_date: Date.new(2026, 7, 3), amount_cents: 400, flow: "bar", label: "Moinette")
        account.account_entries.create!(entry_date: Date.new(2026, 7, 4), amount_cents: 250, flow: "bar", label: "Chips")

        get finance_account_path(account)
        page = Nokogiri::HTML(response.body)
        detail = page.css("tbody.hidden").first

        expect(detail).to be_present
        expect(detail.text).to include("Moinette").and include("Chips")
        expect(detail.css("a").map { |a| a.text }).to all(eq("Supprimer"))
      end
    end

    describe "sans authentification" do
      it "redirige la liste et la fiche vers la connexion" do
      account = create_account
      sign_out user

      get finance_accounts_path
      expect(response).to redirect_to(new_user_session_path)

      get finance_account_path(account)
      expect(response).to redirect_to(new_user_session_path)
      end
    end
end
