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

  # Les montants partent en centimes : c'est React qui les met en forme.
  def props = inertia.props
  def account_names = props[:accounts].pluck("name")

  describe "GET /finance/accounts" do
    it "liste les comptes avec leur solde, du plus débiteur au moins" do
      poor = create_account(name: "Low tech")
      rich = create_account(name: "Semisto")
      rich.account_entries.create!(entry_date: Date.current, amount_cents: 12_000, label: "Bar")
      poor.account_entries.create!(entry_date: Date.current, amount_cents: -500, label: "Règlement")

      get finance_accounts_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/accounts/index")
      expect(account_names).to eq(["Semisto", "Low tech"])
      expect(props[:accounts].pluck("balanceCents")).to eq([12_000, -500])
    end

    it "montre les adultes du ménage, ou la personne du compte" do
      { "Lily" => "child", "Michael" => "adult", "Malau" => "adult" }.each { |name, kind| household.household_members.create!(name: name, kind: kind, started_on: 1.year.ago) }
      household.household_members.create!(name: "Partie", kind: "adult", started_on: 2.years.ago, ended_on: 1.month.ago)
      create_account(kind: "household", name: "Michael & Malau", household: household)
      create_account(kind: "human", name: "Émilie", human: Human.create!(name: "Émilie", status: "active"))
      create_account(name: "Semisto")

      get finance_accounts_path

      people = props[:accounts].to_h { |account| [account["name"], account["people"].pluck("name")] }
      expect(people).to eq("Michael & Malau" => %w[Michael Malau], "Émilie" => ["Émilie"], "Semisto" => [])
    end

    it "affiche l'entrée primaire Comptes et sa sous-navigation" do
      get finance_accounts_path

      expect(current_sidebar_label).to eq("Comptes")
      expect(current_subnav_label(:finance)).to eq("Comptes courants")
    end

    it "filtre les comptes inactifs" do
      create_account(name: "Semisto")
      create_account(name: "Ancien compte", active: false)

      get finance_accounts_path
      expect(account_names).to eq(["Semisto"])

      get finance_accounts_path(filter: "inactive")
      expect(account_names).to eq(["Ancien compte"])

      get finance_accounts_path(filter: "all")
      expect(account_names).to contain_exactly("Ancien compte", "Semisto")
    end

    it "reste lisible quand le compte est ancré sur une personne désactivée" do
      human = Human.create!(name: "Ada Lovelace", status: "active")
      account = create_account(kind: "human", name: "Ada Lovelace", human_id: human.id)
      account.account_entries.create!(entry_date: Date.current, amount_cents: 2_400, label: "Bar")
      human.update_column(:status, "inactive")

      get finance_accounts_path

      expect(response).to have_http_status(:ok)
      expect(props[:accounts].first).to include("name" => "Ada Lovelace", "balanceCents" => 2_400)
    end
  end

  describe "GET /finance/accounts/:id" do
    it "affiche le grand livre, le solde et le solde d'ouverture" do
      account = create_account(opening_balance_cents: 5_000, opening_balance_on: Date.new(2024, 1, 1))
      account.account_entries.create!(entry_date: Date.new(2024, 2, 1), amount_cents: 1_250, label: "Bières")
      account.account_entries.create!(entry_date: Date.new(2024, 3, 1), amount_cents: -3_000, label: "Règlement")

      get finance_account_path(account)

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/accounts/show")
      expect(props[:ledger].pluck("label")).to contain_exactly("Bières", "Règlement")
      expect(props[:account]).to include("balanceCents" => 3_250, # 50 + 12,50 − 30
                                         "openingBalanceCents" => 5_000, "openingBalanceOn" => "1er janvier 2024")
    end

    it "signale les écritures verrouillées" do
      account = create_account
      # Un VRAI décompte : depuis #160, la colonne porte une clé étrangère.
      statement = AccountStatement.create!(member_account: account, period_month: Date.current)
      account.account_entries.create!(entry_date: Date.current, amount_cents: 1_000,
                                      label: "Verrouillée", account_statement_id: statement.id)

      get finance_account_path(account)

      expect(props[:ledger].first["entries"].first).to include("label" => "Verrouillée", "locked" => true)
    end

    it "reste lisible pour un compte ancré sur une personne désactivée" do
      human = Human.create!(name: "Ada Lovelace", status: "active")
      account = create_account(kind: "human", name: "Ada Lovelace", human_id: human.id)
      human.update_column(:status, "inactive")

      get finance_account_path(account)

      expect(response).to have_http_status(:ok)
      expect(props[:account]["name"]).to eq("Ada Lovelace")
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

      expect(response).to redirect_to(new_finance_account_path)
      follow_redirect!
      expect(props[:errors]).to be_present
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
      expect_inertia.to render_component("finance/accounts/edit")
      expect(props[:account]["onBarSheet"]).to be(true)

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

      expect(props[:people].map { |person| person.values_at("name", "inactive") })
        .to eq([["Ada Lovelace", false], ["Manon", true]])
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

    def frise = props[:strip]

    # La case d'un poste pour un mois (1 = janvier).
    def kase(poste, mois) = frise["rows"].find { |row| row["label"] == poste }["cells"][mois - 1]

    it "montre chaque poste mois par mois, chaque case menant au détail du mois" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: 8_842,
                                      label: "Moinette", flow: "bar")

      travel_to Date.new(2026, 12, 6) do
        get finance_account_path(account)
      end

      expect(frise["year"]).to eq(2026)
      expect(kase("Bar", 7)).to include("month" => "juillet 2026", "label" => "En attente", "remainingCents" => 8_842,
                                        "url" => mois_finance_account_path(account, flow: "bar", mois: "2026-07"))
      expect(kase("Bar", 8)["url"]).to be_nil
    end

    it "reste affichée sur un compte à jour" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 3, 31), amount_cents: 5_000, label: "Conso", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 4, 2), amount_cents: -5_000, label: "Virement",
                                      kind: "settlement", flow: "bar")

      travel_to Date.new(2026, 12, 6) do
        get finance_account_path(account)
      end

      expect(kase("Bar", 3)).to include("label" => "Réglé", "amountCents" => 5_000, "remainingCents" => nil, "settledShare" => 100)
    end

    it "feuillette l'année précédente" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2025, 9, 30), amount_cents: 1_000, label: "Conso", flow: "bar")

      travel_to Date.new(2026, 12, 6) do
        get finance_account_path(account, annee: 2025)
      end

      expect(frise["year"]).to eq(2025)
      expect(frise["next"]).to eq("year" => 2026, "url" => finance_account_path(account, annee: 2026))
    end

    it "ouvre le détail d'un mois avec ce qu'il reste de chaque ligne" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 6, 10), amount_cents: 3_000, label: "Moinette", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 6, 30), amount_cents: 5_000, label: "Chips", flow: "bar")
      account.account_entries.create!(entry_date: Date.new(2026, 7, 2), amount_cents: -4_000, label: "Virement",
                                      kind: "settlement", flow: "bar")

      get mois_finance_account_path(account, flow: "bar", mois: "2026-06")

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/accounts/show")
      expect(props[:detail]).to include("kind" => "month", "title" => "Bar, juin 2026", "billedCents" => 8_000,
                                        "settledCents" => 4_000, "remainingCents" => 4_000)
      expect(props[:detail]["status"]["label"]).to eq("Réglé en partie")
      lignes = props[:detail]["lines"].map { |line| line.values_at("date", "label", "amountCents", "remainingCents") }
      expect(lignes).to eq([["10 juin 2026", "Moinette", 3_000, 0], ["30 juin 2026", "Chips", 5_000, 4_000]])
    end

    it "renvoie sur la fiche pour un mois sans facturation" do
      account = create_account(name: "Béné", kind: "household", household: household)

      get mois_finance_account_path(account, flow: "bar", mois: "2026-06")

      expect(response).to redirect_to(finance_account_path(account))
    end
  end

  describe "ce qui reste à régler" do
    def postes = props[:outstanding]["postes"].map { |poste| poste.values_at("label", "amountCents") }

    # Par POSTE, plus par mois : c'est la maille dans laquelle un foyer pense sa
    # dette et fait ses virements (Michael, 2026-09-20).
    it "décompose le solde poste par poste au lieu de l'afficher nu" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 1, 31), amount_cents: 17_000,
                                    label: "Charges habitants", flow: "charges")
      account.account_entries.create!(entry_date: Date.new(2026, 6, 27), amount_cents: 2_500,
                                    label: "Batchcooking", flow: "meal")

      get finance_account_path(account)

      expect(postes).to contain_exactly(["Charges", 17_000], ["Repas", 2_500])
      # Le total est le solde : les deux nombres de la page doivent tomber
      # pareil, sinon la décomposition dit le contraire du solde.
      expect(props[:outstanding]["totalCents"]).to eq(props[:account]["balanceCents"]).and eq(19_500)
      # Le détail d'un poste s'ouvre en fenêtre — il n'est pas déroulé ici.
      expect(props[:outstanding]["postes"].pluck("url")).to include(poste_finance_account_path(account, flow: "charges"))
      expect(props[:detail]).to be_nil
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

      expect(postes).to eq([["Bar", 5_000]])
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

      expect(postes).to eq([["Bar", 5_000]])
    end

    it "ouvre le détail d'un poste en fenêtre" do
      account = create_account(name: "Béné", kind: "household", household: household)
      account.account_entries.create!(entry_date: Date.new(2026, 3, 31), amount_cents: 5_000,
                                    label: "Conso bar", flow: "bar")

      get poste_finance_account_path(account, flow: "bar")

      expect(response).to have_http_status(:ok)
      expect(props[:detail]).to include("kind" => "poste", "title" => "Bar", "count" => 1, "totalCents" => 5_000,
                                        "since" => "31 mars 2026")
      expect(props[:detail]["months"].first["lines"].first["label"]).to eq("Conso bar")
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

      mois = props[:detail]["months"].map { |month| month.values_at("label", "totalCents") }
      expect(mois).to eq([["Avril 2026", 800], ["Mai 2026", 432]])
    end

    it "renvoie sur la fiche quand le poste demandé n'a plus rien à régler" do
      account = create_account(name: "Béné", kind: "household", household: household)

      get poste_finance_account_path(account, flow: "bar")

      expect(response).to redirect_to(finance_account_path(account))
    end

    it "se tait quand le compte est à zéro" do
      account = create_account(name: "Semisto")

      get finance_account_path(account)

      expect(props[:outstanding]).to include("totalCents" => 0, "postes" => [])
    end

    it "détaille ce qui est en sa faveur, versement par versement" do
      account = create_account(name: "Chevêche")
      Finance::RecordSettlement.new(member_account: account, amount_cents: 35_000, received_on: Date.new(2026, 12, 3),
                                    reference: "Loyer décembre", flow: "rent").run!
      account.account_entries.create!(entry_date: Date.new(2026, 12, 12), amount_cents: 2_500, label: "Batch cooking", flow: "meal")

      get finance_account_path(account)

      credit = props[:credits].sole
      expect(credit).to include("label" => "Loyer", "amountCents" => 35_000)
      expect(credit["lines"].sole).to include("communication" => "Loyer décembre", "date" => "3 décembre 2026", "amountCents" => 35_000)
      expect(props[:credits].sum { |c| c["amountCents"] } - props[:outstanding]["totalCents"]).to eq(-props[:account]["balanceCents"])
    end

    it "annonce une avance plutôt qu'une dette quand le compte est créditeur" do
      account = create_account(name: "Semisto")
      account.account_entries.create!(entry_date: Date.current, amount_cents: -4_000, label: "Provision")

      get finance_account_path(account)

      expect(props[:outstanding]).to include("totalCents" => 0, "advanceCents" => 4_000)
    end
  end

    describe "le grand livre replié" do
      def livre = props[:ledger].map { |group| group.values_at("label", "period", "amountCents") }

      it "montre une ligne par canal et par mois plutôt qu'une par bière" do
        account = create_account(name: "Béné", kind: "household", household: household)
        3.times { |i| account.account_entries.create!(entry_date: Date.new(2026, 7, 3 + i), amount_cents: 400, flow: "bar", label: "Moinette") }
        account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: 35_000, flow: "charges", label: "Loyer")

        get finance_account_path(account)

        # Le total du bar, pas 3 × 4,00 ; le loyer, seul sur son canal, tel quel.
        expect(livre).to contain_exactly(["Bar", "Juillet 2026", 1_200], ["Loyer", "31 juillet 2026", 35_000])
      end

      # Un virement fondu dans un total mensuel devient introuvable.
      it "laisse chaque règlement sur sa propre ligne, à sa date" do
        account = create_account(name: "Béné", kind: "household", household: household)
        account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: -35_000, flow: "other", label: "Règlement — Virement")
        account.account_entries.create!(entry_date: Date.new(2026, 7, 31), amount_cents: -5_972, flow: "other", label: "Règlement — Virement")

        get finance_account_path(account)

        expect(livre).to contain_exactly(["Règlement — Virement", "31 juillet 2026", -35_000],
                                         ["Règlement — Virement", "31 juillet 2026", -5_972])
      end

      # Le détail reste atteignable : c'est là que vit la suppression d'une
      # écriture, et la vérification d'une ligne contestée.
      it "garde le détail de chaque groupe dans la page, replié" do
        account = create_account(name: "Béné", kind: "household", household: household)
        account.account_entries.create!(entry_date: Date.new(2026, 7, 3), amount_cents: 400, flow: "bar", label: "Moinette")
        account.account_entries.create!(entry_date: Date.new(2026, 7, 4), amount_cents: 250, flow: "bar", label: "Chips")

        get finance_account_path(account)

        expect(props[:ledger].size).to eq(1)
        entries = props[:ledger].first["entries"]
        expect(entries.pluck("label")).to contain_exactly("Moinette", "Chips")
        expect(entries.pluck("url")).to match_array(account.account_entries.map { |entry| finance_account_entry_path(account, entry) })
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
