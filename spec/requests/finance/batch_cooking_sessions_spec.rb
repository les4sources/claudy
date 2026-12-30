require "rails_helper"

# Epic #246 — l'écran Finances > Batch cooking.
RSpec.describe "Finances > Batch cooking", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "steph@les4sources.be", password: "password123") }

  let(:cheveche) { Household.create!(name: "Chevêche", kind: "resident") }
  let(:merle) { Household.create!(name: "Merle", kind: "resident") }
  let!(:compte_cheveche) { MemberAccount.create!(kind: "household", household: cheveche, name: "Chevêche") }
  let!(:compte_merle) { MemberAccount.create!(kind: "household", household: merle, name: "Merle") }

  let(:stephanie) { Human.create!(name: "Stéphanie") }
  let!(:membre_stephanie) do
    HouseholdMember.create!(household: cheveche, name: "Stéphanie", kind: "adult",
                            human: stephanie, started_on: Date.new(2024, 1, 1))
  end
  # Un enfant qui cuisine mais qui n'existe pas encore comme personne : le cas
  # que l'écran doit refuser en disant quoi faire.
  let!(:membre_lou) do
    HouseholdMember.create!(household: cheveche, name: "Lou", kind: "child",
                            started_on: Date.new(2024, 1, 1))
  end

  before do
    sign_in user
    seed_rate("meal.batchcooking.per_person", 500)
    seed_rate("meal.batchcooking.cook_volunteering", 350)
    Pricing::Rates.reset!
  end

  def seed_rate(key, cents)
    rate = Rate.find_or_create_by!(key: key) { |r| r.amount_cents = cents }
    rate.rate_versions.create!(amount_cents: cents, active_from: RateVersion::ORIGIN)
  end

  def payload(servings: {}, cooks: {}, cooked_on: "2026-09-12", notes: nil, meals_count: 1)
    { batch_cooking_session: { cooked_on: cooked_on, notes: notes, meals_count: meals_count },
      servings: servings, cooks: cooks }
  end

  def session_error = inertia.props[:errors].to_h.symbolize_keys[:base]

  describe "GET /finance/batch_cooking_sessions/new" do
    def account_ids = inertia.props[:accounts].map { |account| account["id"] }

    it "propose chaque compte de ménage actif et chaque membre présent" do
      get new_finance_batch_cooking_session_path

      expect_inertia.to render_component("finance/batch_cooking_sessions/new")
      expect(account_ids).to contain_exactly(compte_cheveche.id, compte_merle.id)
      expect(inertia.props[:members].map { |member| member["id"] }).to contain_exactly(membre_stephanie.id, membre_lou.id)
    end

    it "montre le ménage de chacun et signale un enfant sans personne" do
      get new_finance_batch_cooking_session_path

      membres = inertia.props[:members].index_by { |member| member["id"] }
      expect(membres[membre_lou.id]).to include("household" => "Chevêche", "child" => true, "createUrl" => new_human_path(name: "Lou"))
      expect(membres[membre_stephanie.id]["createUrl"]).to be_nil
    end

    it "pré-remplit cinq repas et donne les deux tarifs du jour à l'aperçu" do
      get new_finance_batch_cooking_session_path

      expect(inertia.props[:session]["mealsCount"]).to eq("5")
      expect(inertia.props[:servingPriceCents]).to eq(500)
      expect(inertia.props[:cookPriceCents]).to eq(350)
    end

    it "propose le compte personnel d'une personne sans ménage, sous les ménages" do
      manon = Human.create!(name: "Manon")
      compte_manon = MemberAccount.create!(kind: "human", human: manon, name: "Manon")

      get new_finance_batch_cooking_session_path

      expect(account_ids.last).to eq(compte_manon.id)
    end

    it "ne propose pas le compte personnel d'un membre de ménage" do
      compte_stephanie = MemberAccount.for_human!(stephanie)

      get new_finance_batch_cooking_session_path

      expect(account_ids).not_to include(compte_stephanie.id)
    end

    it "ne propose pas un compte désactivé" do
      compte_merle.update!(active: false)

      get new_finance_batch_cooking_session_path

      expect(account_ids).not_to include(compte_merle.id)
    end
  end

  describe "POST /finance/batch_cooking_sessions" do
    it "enregistre la session et pose ses écritures" do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3", compte_merle.id => "2" },
                           cooks: { membre_stephanie.id => { selected: "1", portions: "5" } })

      expect(response).to redirect_to(finance_batch_cooking_sessions_path)
      session = BatchCookingSession.last
      expect(session.cooked_on).to eq(Date.new(2026, 9, 12))
      expect(session.total_portions).to eq(5)
      expect(compte_cheveche.account_entries.sum(:amount_cents)).to eq(1_500)
      expect(compte_merle.account_entries.sum(:amount_cents)).to eq(1_000)
      expect(MemberAccount.find_by(human_id: stephanie.id).balance_cents).to eq(-1_750)
    end

    # Le scénario de l'issue #307 : 5 repas, deux familles de 3 et 2 personnes.
    it "multiplie les personnes par le nombre de repas préparés" do
      post finance_batch_cooking_sessions_path,
           params: payload(meals_count: "5",
                           servings: { compte_cheveche.id => "3", compte_merle.id => "2" })

      session = BatchCookingSession.last
      expect(session.meals_count).to eq(5)
      expect(session.total_portions).to eq(25)
      expect(compte_cheveche.account_entries.first.quantity).to eq(15)
      expect(compte_cheveche.account_entries.sum(:amount_cents)).to eq(7_500)
      expect(compte_merle.account_entries.first.quantity).to eq(10)
      expect(compte_merle.account_entries.sum(:amount_cents)).to eq(5_000)
    end

    it "ignore une famille laissée vide" do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3", compte_merle.id => "" })

      expect(BatchCookingSession.last.servings.count).to eq(1)
      expect(compte_merle.account_entries.count).to eq(0)
    end

    it "refuse un cuisinier qui n'existe pas comme personne, et dit quoi faire" do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3" },
                           cooks: { membre_lou.id => { selected: "1", portions: "3" } })

      follow_redirect!
      expect(session_error).to include("Lou").and include("pas encore comme personne")
      expect(BatchCookingSession.count).to eq(0)
      expect(AccountEntry.count).to eq(0)
    end

    # Timéo, 2026-12-30 : sa fiche existait, mais rien ne la reliait au ménage.
    it "propose la fiche au nom du membre, puis le relie et le paie" do
      lou = Human.create!(name: "Lou")
      get new_finance_batch_cooking_session_path
      expect(inertia.props[:members].find { |member| member["id"] == membre_lou.id })
        .to include("linkTo" => "Lou", "createUrl" => nil, "householdUrl" => nil)

      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3" },
                           cooks: { membre_lou.id => { selected: "1", portions: "3" } })

      expect(response).to redirect_to(finance_batch_cooking_sessions_path)
      expect(membre_lou.reload.human).to eq(lou)
      expect(MemberAccount.find_by(human_id: lou.id).balance_cents).to eq(-1_050)
    end

    it "ne propose pas une fiche déjà reliée à quelqu'un d'autre" do
      lou = Human.create!(name: "Lou")
      HouseholdMember.create!(household: merle, name: "Lou B.", human: lou, started_on: Date.new(2024, 1, 1))

      get new_finance_batch_cooking_session_path

      expect(inertia.props[:members].find { |member| member["id"] == membre_lou.id })
        .to include("linkTo" => nil, "createUrl" => new_human_path(name: "Lou"), "householdUrl" => edit_finance_household_path(cheveche))
    end

    it "ne relie personne quand la session est refusée" do
      Human.create!(name: "Lou")
      compte_merle.update!(active: false)

      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_merle.id => "2" }, cooks: { membre_lou.id => { selected: "1", portions: "2" } })

      expect(membre_lou.reload.human_id).to be_nil
    end

    it "facture une personne sans ménage sur son compte personnel" do
      manon = Human.create!(name: "Manon")
      compte_manon = MemberAccount.create!(kind: "human", human: manon, name: "Manon")

      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_manon.id => "1" })

      expect(response).to redirect_to(finance_batch_cooking_sessions_path)
      expect(compte_manon.account_entries.sum(:amount_cents)).to eq(500)
    end

    it "refuse un ménage servi dont le compte est désactivé" do
      compte_merle.update!(active: false)

      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_merle.id => "2" })

      follow_redirect!
      expect(session_error).to be_present
      expect(BatchCookingSession.count).to eq(0)
      expect(AccountEntry.count).to eq(0)
    end
  end

  describe "PATCH /finance/batch_cooking_sessions/:id" do
    let(:session) do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3" },
                           cooks: { membre_stephanie.id => { selected: "1", portions: "3" } })
      BatchCookingSession.last
    end

    it "régénère les écritures quand le nombre de personnes change" do
      patch finance_batch_cooking_session_path(session),
            params: payload(servings: { compte_cheveche.id => "5" },
                            cooks: { membre_stephanie.id => { selected: "1", portions: "5" } })

      expect(response).to redirect_to(finance_batch_cooking_sessions_path)
      expect(compte_cheveche.account_entries.sum(:amount_cents)).to eq(2_500)
      expect(MemberAccount.find_by(human_id: stephanie.id).balance_cents).to eq(-1_750)
      expect(AccountEntry.count).to eq(2)
    end

    it "refuse la modification quand une écriture est verrouillée" do
      seance = session
      compte_cheveche.account_entries.first.update!(locked_at: Time.current)

      patch finance_batch_cooking_session_path(seance),
            params: payload(servings: { compte_cheveche.id => "5" })

      follow_redirect!
      expect(session_error).to include("contre-écriture")
      expect(compte_cheveche.account_entries.first.amount_cents).to eq(1_500)
    end

    # La case porte des PERSONNES : rouvrir une session à 5 repas ne doit pas
    # rendre 15 dans la case, sinon la sauvegarde suivante facture 75 portions.
    it "rouvre la session avec ses PERSONNES déjà saisies, pas ses portions" do
      seance = session
      seance.update!(meals_count: 5)

      get edit_finance_batch_cooking_session_path(seance)

      expect(inertia.props[:accounts].find { |account| account["id"] == compte_cheveche.id }["people"]).to eq("3")
      expect(inertia.props[:members].find { |member| member["id"] == membre_stephanie.id })
        .to include("selected" => true, "portions" => "3")
    end

    # Manon, 2026-12-30 : partie depuis, elle disparaissait du formulaire, et
    # enregistrer revenait à retirer sa charge, figée par un décompte.
    it "ajoute un cuisinier à 0 € à une session figée, sans toucher une écriture" do
      compte_manon = MemberAccount.create!(kind: "human", human: Human.create!(name: "Manon"), name: "Manon")
      eline = Human.create!(name: "Eline")
      membre_eline = HouseholdMember.create!(household: cheveche, name: "Eline", kind: "child", human: eline, started_on: Date.new(2026, 10, 1))
      seance = BatchCookingSession.create!(cooked_on: Date.new(2026, 9, 12), meals_count: 1)
      [compte_cheveche, compte_merle, compte_manon].each { |compte| seance.servings.create!(member_account: compte, people: 2) }
      seance.cooks.create!(human: eline, portions: 6)
      Finance::RecordBatchCooking.new(session: seance).run!
      AccountEntry.update_all(locked_at: Time.current)
      [compte_merle, compte_manon].each { |compte| compte.update!(active: false) }
      avant = AccountEntry.order(:id).map(&:attributes)

      get edit_finance_batch_cooking_session_path(seance)
      servings = inertia.props[:accounts].to_h { |account| [account["id"], account["people"]] }
      cooks = inertia.props[:members].select { |member| member["selected"] }
                     .to_h { |member| [member["id"], { selected: "1", portions: member["portions"] }] }
      expect(servings.compact_blank).to eq(compte_cheveche.id => "2", compte_merle.id => "2", compte_manon.id => "2")
      expect(cooks.keys).to eq([membre_eline.id])

      patch finance_batch_cooking_session_path(seance),
            params: payload(servings: servings, cooks: cooks.merge(membre_stephanie.id => { selected: "1", portions: "0" }))

      expect(response).to redirect_to(finance_batch_cooking_sessions_path)
      expect(seance.cooks.reload.pluck(:human_id, :portions)).to contain_exactly([eline.id, 6], [stephanie.id, 0])
      expect(AccountEntry.order(:id).map(&:attributes)).to eq(avant)
    end

    it "garde un cuisinier sans ménage, que le formulaire ne montre pas" do
      seance = session
      seance.cooks.create!(human: Human.create!(name: "Eline"), portions: 0)

      patch finance_batch_cooking_session_path(seance),
            params: payload(servings: { compte_cheveche.id => "3" }, cooks: { membre_stephanie.id => { selected: "1", portions: "3" } })

      expect(seance.cooks.reload.count).to eq(2)
    end
  end

  # Les convives chantent merci aux cuisiniers, juste après l'enregistrement.
  describe "le merci après une nouvelle session" do
    def names(key) = inertia.props[:thanks][key].map { |person| person["name"] }

    def record(cooks: { membre_stephanie.id => { selected: "1", portions: "3" } }, servings: { compte_cheveche.id => "3" })
      post finance_batch_cooking_sessions_path, params: payload(servings: servings, cooks: cooks)
      follow_redirect!
    end

    before do
      timeo = Human.create!(name: "Timéo")
      @membre_timeo = HouseholdMember.create!(household: cheveche, name: "Timéo", kind: "child", human: timeo, started_on: Date.new(2024, 1, 1))
      HouseholdMember.create!(household: cheveche, name: "Parti", kind: "adult", started_on: Date.new(2024, 1, 1), ended_on: Date.new(2025, 1, 1))
      HouseholdMember.create!(household: merle, name: "Merlin", kind: "adult", started_on: Date.new(2024, 1, 1))
    end

    it "réunit les familles servies, présentes ce jour-là, sans les cuisiniers" do
      record

      expect(names("cooks")).to eq(["Stéphanie"])
      expect(names("guests")).to contain_exactly("Lou", "Timéo")
    end

    it "remercie tous les cuisiniers, les adultes d'abord" do
      record(cooks: { @membre_timeo.id => { selected: "1", portions: "3" }, membre_stephanie.id => { selected: "1", portions: "0" } })

      expect(names("cooks")).to eq(%w[Stéphanie Timéo])
      expect(names("guests")).to eq(["Lou"])
    end

    it "compte aussi une personne servie sur son compte personnel" do
      manon = Human.create!(name: "Manon")
      compte = MemberAccount.create!(kind: "human", human: manon, name: "Manon")

      record(servings: { compte.id => "1" })

      expect(names("guests")).to eq(["Manon"])
    end

    it "ne se dit qu'une fois, et pas en corrigeant une session" do
      record
      get finance_batch_cooking_sessions_path
      expect(inertia.props[:thanks]).to be_nil

      patch finance_batch_cooking_session_path(BatchCookingSession.last),
            params: payload(servings: { compte_cheveche.id => "4" }, cooks: { membre_stephanie.id => { selected: "1", portions: "4" } })
      follow_redirect!
      expect(inertia.props[:thanks]).to be_nil
    end

    it "se tait sans cuisinier" do
      record(cooks: {})

      expect(inertia.props[:thanks]).to be_nil
    end
  end

  describe "GET /finance/batch_cooking_sessions" do
    it "liste les sessions avec leurs totaux facturé et dû" do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3" }, notes: "Soupes et curry",
                           cooks: { membre_stephanie.id => { selected: "1", portions: "3" } })

      get finance_batch_cooking_sessions_path

      expect_inertia.to render_component("finance/batch_cooking_sessions/index")
      expect(inertia.props[:sessions].sole).to include("notes" => "Soupes et curry", "billedCents" => 1_500, "dueCents" => 1_050)
      expect(inertia.props[:payables].sole).to include("dueCents" => 1_050, "iban" => nil)
    end

    it "montre qui a cuisiné, la plus grande part d'abord, même quelqu'un qui est parti" do
      session = BatchCookingSession.create!(cooked_on: "2026-09-12")
      session.cooks.create!(human: stephanie, portions: 2)
      session.cooks.create!(human: Human.create!(name: "Timéo"), portions: 5)
      stephanie.update!(status: "inactive")

      get finance_batch_cooking_sessions_path

      expect(inertia.props[:sessions].sole["cooks"].map { |cook| cook.slice("name", "initials", "photoUrl") })
        .to eq([{ "name" => "Timéo", "initials" => "T", "photoUrl" => nil }, { "name" => "Stéphanie", "initials" => "S", "photoUrl" => nil }])
    end

    it "montre le nombre de repas de chaque session" do
      post finance_batch_cooking_sessions_path,
           params: payload(meals_count: "5", servings: { compte_cheveche.id => "3" })

      get finance_batch_cooking_sessions_path

      expect(inertia.props[:sessions].sole).to include("meals" => 5, "portions" => 15, "billedCents" => 7_500)
    end
  end

  describe "DELETE /finance/batch_cooking_sessions/:id" do
    it "emporte les écritures de la session" do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3" })
      seance = BatchCookingSession.last

      delete finance_batch_cooking_session_path(seance)

      expect(AccountEntry.count).to eq(0)
      expect(BatchCookingSession.count).to eq(0)
    end

    it "refuse quand une écriture est rattachée à un décompte émis" do
      post finance_batch_cooking_sessions_path,
           params: payload(servings: { compte_cheveche.id => "3" })
      seance = BatchCookingSession.last
      compte_cheveche.account_entries.first.update!(locked_at: Time.current)

      delete finance_batch_cooking_session_path(seance)

      expect(flash[:alert]).to include("contre-écriture")
      expect(BatchCookingSession.count).to eq(1)
      expect(AccountEntry.count).to eq(1)
    end
  end
end
