require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/queue_helpers")

# L'écran « À affecter » et son compteur : le seul indicateur qui dit, en un
# coup d'œil, si la comptabilité du mois est à jour. Ce que ces specs gardent,
# c'est qu'il puisse vraiment tomber à zéro.
RSpec.describe "Finances > Trésorerie", type: :request do
  include FinanceBuilders
  include QueueHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:bank_account) { build_general_account(code: "550000", name: "Banque") }
  let!(:revenue) { build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue") }
  let!(:cash_account) { build_cash_account(entity, bank_account) }
  let!(:accueil) { Team.create!(name: "Pôle Accueil", kind: "economic") }

  before { sign_in user }

  it "crée une ligne de trésorerie à la main" do
    expect {
      post finance_cash_entries_path,
           params: { cash_entry: { cash_account_id: cash_account.id, entry_date: "2026-06-15",
                                   amount: "1300,00", label: "Virement groupe Dupont" } }
    }.to change { CashEntry.count }.by(1)

    expect(CashEntry.last.amount_cents).to eq(130_000)
  end

  # Recopié d'une facture, avec son séparateur de milliers.
  it "lit un montant à milliers comme il est écrit" do
    ["1 234,56", "1.234,56", "1\u202F234,56 €"].each do |montant|
      post finance_cash_entries_path,
           params: { cash_entry: { cash_account_id: cash_account.id, entry_date: "2026-06-15",
                                   amount: montant, label: "Virement #{montant}" } }

      expect(CashEntry.find_by!(label: "Virement #{montant}").amount_cents).to eq(123_456)
    end
  end

  # Issue #202 — l'écran faisait, pour CHAQUE ligne en attente, un rapprochement
  # de séjour à plus d'une seconde. À 10 133 lignes reprises, il demandait plus de
  # trois heures et tombait en timeout. Tout le travail est désormais borné à la
  # page affichée ; seul le compteur reste global.
  describe "avec plus d'une page de lignes en attente" do
    let(:par_page) { Finance::UnallocatedQueue::PAR_PAGE }

    before { (par_page + 5).times { |n| build_cash_entry(cash_account, amount_cents: 1_000 + n) } }

    # Deux fois les 25 lignes d'origine (Michael, 2026-09-30).
    it "affiche 50 lignes par page" do
      expect(par_page).to eq(50)
    end

    it "annonce le TOTAL en attente, pas la taille de la page" do
      get finance_unallocated_cash_entries_path

      expect(inertia.props[:counts]["pending"]).to eq(par_page + 5)
      expect(inertia.props[:page]).to include("number" => 1, "count" => 2)
    end

    it "n'affiche qu'une page de lignes" do
      get finance_unallocated_cash_entries_path

      expect(lignes_de_file.size).to eq(par_page)
    end

    # Le coût par ligne est ce qui faisait tomber l'écran : il ne doit s'appliquer
    # qu'aux lignes visibles.
    it "ne crée pas de suggestion pour les lignes hors page" do
      expect { get finance_unallocated_cash_entries_path }
        .to change { AllocationSuggestion.count }.by_at_most(par_page)
    end

    it "supporte une page au-delà de la dernière" do
      get finance_unallocated_cash_entries_path, params: { page: 99 }

      expect(response).to have_http_status(:ok)
    end
  end


  describe "la fiche d'une ligne" do
    let!(:entry) { build_cash_entry(cash_account, entry_date: Date.new(2026, 6, 15)) }

    it "montre la date du mouvement" do
      get finance_cash_entry_path(entry)

      expect(inertia.props[:entry]).to include("date" => "15 juin 2026", "valueDate" => nil)
    end

    it "ajoute la date de valeur quand elle diffère" do
      entry.update!(value_date: Date.new(2026, 6, 17))

      get finance_cash_entry_path(entry)

      expect(inertia.props[:entry]["valueDate"]).to eq("17 juin 2026")
    end
  end

  describe "l'écran à affecter" do
    let!(:entry) { build_cash_entry(cash_account, amount_cents: 130_000) }

    it "montre ce qui reste et rien d'autre" do
      get finance_unallocated_cash_entries_path

      expect_inertia.to render_component("finance/cash_entries/unallocated")
      expect(titres_de_file).to eq(["Virement client"])
    end

    # Le geste complet : affecter le solde d'une ligne la comptabilise dans la
    # foulée. Demander un second clic pour une action qui n'a plus de décision à
    # prendre, c'est la meilleure façon de laisser des lignes en plan.
    it "affecte, comptabilise et vide le compteur" do
      post finance_cash_entry_allocations_path(entry),
           params: { cash_allocation: { general_account_id: revenue.id, team_id: accueil.id,
                                        legal_entity_id: entity.id, amount: "1300,00" } }

      expect(entry.reload.status).to eq("allocated")
      expect(entry.journal_entry).to be_present

      get finance_unallocated_cash_entries_path
      expect(inertia.props[:counts]["pending"]).to eq(0)
      expect(lignes_de_file).to be_empty
    end

    it "annonce ce qui reste après une affectation partielle" do
      post finance_cash_entry_allocations_path(entry),
           params: { cash_allocation: { general_account_id: revenue.id, legal_entity_id: entity.id,
                                        amount: "800,00" } }

      expect(entry.reload.status).to eq("pending")
      expect(entry.remaining_cents).to eq(50_000)
      expect(flash[:notice]).to include("reste")
    end
  end

  # Affecter sans recharger (Michael, 2026-09-30) : un geste fait DEPUIS la file
  # y revient avec la seule ligne touchée. Affectée, elle sort de la page ; hors
  # de la file, la redirection d'avant reste.
  describe "un geste fait depuis la file" do
    let!(:entry) { build_cash_entry(cash_account, amount_cents: 130_000) }
    let(:depuis_la_file) { venant_de(finance_unallocated_cash_entries_path(page: 1)) }

    def affecter(montant, headers: depuis_la_file)
      post finance_cash_entry_allocations_path(entry),
           params: { from_unallocated: "1",
                     cash_allocation: { general_account_id: revenue.id, legal_entity_id: entity.id, amount: montant } },
           headers: headers
    end

    it "retire la ligne entièrement affectée et revient à la même page" do
      affecter("1300,00")

      expect(response).to redirect_to(finance_unallocated_cash_entries_path(page: 1))
      expect(flash[:notice]).to eq("Ligne entièrement affectée et comptabilisée.")
      expect(ligne_touchee).to eq("id" => entry.id, "error" => nil, "line" => nil)
      expect(inertia.props[:counts]["pending"]).to eq(0)
      expect(entry.reload.status).to eq("allocated")
    end

    it "redessine en place une ligne encore incomplète" do
      affecter("800,00")

      expect(ligne_touchee["line"]).to include("id" => entry.id, "remainingCents" => 50_000, "started" => true)
      expect(inertia.props[:counts]["pending"]).to eq(1)
    end

    it "écrit le refus DANS la ligne" do
      affecter("2000,00")

      expect(flash[:alert]).to be_nil
      touchee = ligne_touchee
      expect(touchee["error"]).to be_present
      expect(touchee["line"]["id"]).to eq(entry.id)
      expect(entry.reload.cash_allocations).to be_empty
    end

    it "redirige vers la file sans page d'origine connue" do
      affecter("1300,00", headers: {})

      expect(response).to redirect_to(finance_unallocated_cash_entries_path)
    end

    it "redirige comme avant depuis la fiche de la ligne" do
      post finance_cash_entry_allocations_path(entry),
           params: { cash_allocation: { general_account_id: revenue.id, legal_entity_id: entity.id, amount: "1300,00" } },
           headers: venant_de(finance_cash_entry_path(entry))

      expect(response).to redirect_to(finance_cash_entry_path(entry))
    end

    it "ne rejoue pas le geste à la visite suivante" do
      affecter("800,00")
      follow_redirect!
      get finance_unallocated_cash_entries_path

      expect(inertia.props[:touched]).to be_nil
    end
  end

  # Issue #289 — le formulaire proposait la PREMIÈRE entité par ordre
  # alphabétique, sur toutes les lignes. Le compte de trésorerie porte pourtant
  # déjà son entité : c'est elle le défaut juste.
  describe "le formulaire d'affectation" do
    # « Ahinvaux » passe AVANT « Fondation de test » : sans présélection, c'est
    # lui que le navigateur retiendrait.
    let!(:autre_entite) { build_legal_entity(name: "Ahinvaux SRL", form: "srl") }
    let!(:entry) { build_cash_entry(cash_account, amount_cents: 130_000) }

    it "présélectionne l'entité du compte sur l'écran à affecter" do
      get finance_unallocated_cash_entries_path

      expect(ligne_de_file(entry)["form"]["entityId"]).to eq(entity.id.to_s)
    end

    it "présélectionne l'entité du compte sur la page de détail" do
      get finance_cash_entry_path(entry)

      expect(inertia.props[:form]["line"]["entityId"]).to eq(entity.id.to_s)
    end

    it "laisse le choix des autres entités" do
      get finance_unallocated_cash_entries_path

      expect(inertia.props[:list]["choices"]["entities"]).to include({ "value" => autre_entite.id.to_s, "label" => autre_entite.name })
    end

    # Deviner le pôle ou le compte serait une affectation déguisée.
    it "ne propose ni pôle ni compte d'office" do
      get finance_unallocated_cash_entries_path

      expect(ligne_de_file(entry)["form"].keys).to contain_exactly("entityId", "craft", "consignorId", "allocateUrl")
    end
  end

  # Issue #289 — l'écran des règles n'était atteignable par aucun lien de
  # l'application. Le moteur tournait pour personne.
  describe "l'accès aux règles d'affectation" do
    let!(:entry) { build_cash_entry(cash_account) }

    it "propose les règles depuis l'écran à affecter" do
      get finance_unallocated_cash_entries_path

      expect(inertia.props[:urls]["rules"]).to eq(finance_allocation_rules_path)
    end

    it "liste les règles dans la sous-navigation Comptabilité" do
      get finance_unallocated_cash_entries_path

      expect(response.body).to match(/Règles d(?:&#39;|')affectation/)
    end
  end

  describe "la passation" do
    let!(:entry) do
      e = build_cash_entry(cash_account, amount_cents: 60_000)
      allocate(e, account: revenue, amount_cents: 60_000, entity: entity)
      e
    end

    it "annule une passation en contre-passant" do
      Accounting::PostCashEntry.new(cash_entry: entry).run!

      expect {
        post unpost_finance_cash_entry_path(entry)
      }.to change { JournalEntry.count }.by(1)

      expect(entry.reload.status).to eq("pending")
    end
  end

  describe "l'exclusion" do
    let!(:entry) { build_cash_entry(cash_account) }

    it "exige un motif" do
      post exclude_finance_cash_entry_path(entry), params: { reason: "" }

      expect(entry.reload.status).to eq("pending")
    end

    it "exclut avec son motif" do
      post exclude_finance_cash_entry_path(entry), params: { reason: "Doublon d'import" }

      expect(entry.reload.status).to eq("excluded")
      expect(entry.excluded_reason).to eq("Doublon d'import")
    end
  end

  describe "la balance analytique" do
    it "montre la part non affectée à un pôle plutôt que de la répartir" do
      entry = build_cash_entry(cash_account, amount_cents: 100_000)
      allocate(entry, account: revenue, amount_cents: 60_000, entity: entity, team: accueil)
      allocate(entry, account: revenue, amount_cents: 40_000, entity: entity)
      Accounting::PostCashEntry.new(cash_entry: entry).run!

      get finance_analytic_balance_path(from: "2026-01-01", to: "2026-12-31")

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:rows]).to contain_exactly(include("name" => "Pôle Accueil", "revenueCents" => 60_000, "netCents" => 60_000))
      expect(inertia.props[:unallocated]).to include("revenueCents" => 40_000)
    end
  end

  # Michael, 2026-11-26 : une recherche sur deux années mélangeait « 14 MARS »
  # de 2025 et de 2026. La pastille porte l'année hors année en cours, et la
  # date complète au survol.
  describe "la pastille de date" do
    include ActiveSupport::Testing::TimeHelpers

    around { |ex| travel_to(Date.new(2026, 11, 26)) { ex.run } }

    before do
      build_cash_entry(cash_account, entry_date: Date.new(2025, 3, 14), label: "Ligne de 2025")
      build_cash_entry(cash_account, entry_date: Date.new(2026, 3, 14), label: "Ligne de 2026")
    end

    it "donne la date complète au survol et l'année quand elle n'est pas l'année en cours" do
      [finance_cash_entries_path, finance_unallocated_cash_entries_path].each do |chemin|
        get chemin, params: { from: "2025-01-01", to: "2026-12-31" }

        jours = inertia.props[:days] || inertia.props[:list]["days"]
        expect(jours.to_h { |day| [day["title"], day["year"]] }).to include("vendredi 14 mars 2025" => 2025, "samedi 14 mars 2026" => nil)
      end
    end
  end
end
