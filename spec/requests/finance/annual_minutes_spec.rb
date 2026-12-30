require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# « Préparer le PV » : le procès-verbal qui approuve les comptes annuels, écrit
# dans Documents (séance avec Gaëlle du 2026-12-29).
RSpec.describe "Finances > PV annuel des comptes", type: :request do
  include FinanceBuilders

  let(:user) { User.create!(email: "pv-annuel@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity(name: "Fondation du Verger") }
  let(:year) { build_fiscal_year(entity, year: 2025) }
  let(:bank) { build_general_account(code: "550000", name: "Banque") }
  let(:loyer) { build_general_account(code: "613000", name: "Loyers", klass: 6, nature: "expense") }
  let(:repas) { build_general_account(code: "700100", name: "Repas", klass: 7, nature: "revenue") }

  let(:meeting) do
    { held_on: "2026-06-24", convened_on: "2026-06-01", started_at: "20h", place: "au siège", chair: "Ada Pommier", secretary: "Léo Prunier",
      seat: "Rue du Verger 1, 5000 Namur", company_number: "0123.456.789",
      people: [{ name: "Ada Pommier", attendance: "present" }, { name: "Léo Prunier", attendance: "present" },
               { name: "Mia Noyer", attendance: "represented", represented_by: "Ada Pommier" }] }
  end

  before do
    sign_in user
    year
    build_fiscal_year(entity, year: 2026)
    post_simple_entry(entity: entity, debit_account: bank, credit_account: repas, amount_cents: 500_000, entry_date: Date.new(2025, 5, 2))
    post_simple_entry(entity: entity, debit_account: loyer, credit_account: bank, amount_cents: 620_000, entry_date: Date.new(2025, 6, 2))
  end

  def prepare(changes = {}) = post(finance_annual_minutes_path, params: { fiscal_year_id: year.id, meeting: meeting.merge(changes) })
  def minutes = DocumentFile.order(:id).last.text.tr("\u00a0", " ")

  it "s'ouvre depuis les comptes annuels, sur l'exercice affiché" do
    get finance_annual_accounts_path(fiscal_year_id: year.id)
    url = inertia.props[:accounts]["urls"]["minutes"]
    get url

    expect_inertia.to render_component("finance/annual_minutes/new")
    expect(inertia.props).to include(yearLabel: "2025", entityName: "Fondation du Verger", existing: [])
    expect(inertia.props[:deadline]).to eq("date" => "2026-06-30", "label" => "30 juin 2026")
    expect(inertia.props[:rules]).to include("noticeDays" => 15, "ofMeeting" => "de la réunion des administrateurs")
    expect(inertia.props[:warnings].join).to include("Exercice ouvert")
  end

  it "écrit le PV dans Documents, rempli avec les chiffres de l'exercice" do
    prepare

    file = DocumentFile.last
    expect(response).to redirect_to(documents_file_path(file))
    expect(file.name).to eq("PV comptes 2025 - Fondation du Verger.md")
    expect(file.folder.path_label).to eq("Gouvernance › PV annuels")
    expect(file).to be_markdown
    expect(minutes).to include("# Procès-verbal de la réunion des administrateurs du 24 juin 2026", "- Forme juridique : Fondation privée",
                               "se clôturent par une perte de 1 200,00 €", "| **Résultat à reporter** | **−1 200,00 €** |",
                               "soit 23 jours avant la séance.", "| Mia Noyer | Représenté·e | par Ada Pommier |",
                               "Présents : 2. Représentés : 1. Excusés : 0. Total : 3.")
  end

  it "reprend les comptes approuvés, et laisse à compléter un bilan qu'ils n'ont pas" do
    Accounting::CloseFiscalYear.new(fiscal_year: year, opening: "none").run!
    Accounting::RecordApprovedStatement.new(fiscal_year: year.reload, balances: { repas => -700_000, loyer => 620_000 }, source: "Winbooks").run!
    prepare

    expect(minutes).to include("se clôturent par un bénéfice de 800,00 €", "un total du bilan de **[à compléter : bilan approuvé")
  end

  it "ne fait pas d'une fondation une assemblée générale" do
    prepare

    expect(minutes).not_to match(/assemblée/i)
    expect(minutes).to include("Conflits d'intérêts", "aucun budget 2026 n'est enregistré dans Claudy")
  end

  it "laisse à compléter tout ce qui se décide en séance, et le dit provisoire" do
    prepare

    expect(minutes).to include("**Décision sur les comptes :** **[à compléter", "**Décision sur la décharge :** **[à compléter", "la séance est levée à **[à compléter : heure]**",
                               "> **Projet préparé par Claudy", "> - Exercice ouvert")
  end

  it "reprend le budget de l'année suivante quand il est enregistré" do
    BudgetLine.create!(year: 2026, legal_entity: entity, general_account: repas, amount_cents: 900_000)
    prepare

    expect(minutes).to include("| Produits | 9 000,00 € |", "**Décision sur le budget :**")
  end

  it "signale une convocation trop courte" do
    prepare(convened_on: "2026-06-20")

    expect(minutes).to include("soit 4 jours avant la séance. Ce délai est inférieur aux 15 jours prévus")
  end

  it "garde les personnes et les mentions pour l'an prochain, hors de l'historique" do
    expect { prepare }.not_to(change { PaperTrail::Version.where(item_type: "LegalEntity").count })

    get new_finance_annual_minute_path(fiscal_year_id: year.id)
    kept = inertia.props[:meeting]
    expect(kept).to include("chair" => "Ada Pommier", "companyNumber" => "0123.456.789", "heldOn" => "")
    expect(kept["people"].map { |person| person.values_at("name", "attendance") }).to eq([["Ada Pommier", ""], ["Léo Prunier", ""], ["Mia Noyer", ""]])
    expect(inertia.props[:existing].map { |file| file["name"] }).to eq(["PV comptes 2025 - Fondation du Verger.md"])
  end

  it "n'écrase jamais un PV déjà préparé" do
    2.times { prepare }

    expect(DocumentFile.pluck(:name)).to contain_exactly("PV comptes 2025 - Fondation du Verger.md", "PV comptes 2025 - Fondation du Verger (2).md")
    expect(DocumentFolder.count).to eq(2)
  end

  it "refuse une réunion sans date, sans personne ou avant la fin de l'exercice" do
    prepare(held_on: "", people: [{ name: " " }])
    follow_redirect!
    expect(inertia.props[:errors]).to include("heldOn" => "Choisis la date de la réunion", "people" => "Ajoute au moins une personne")

    prepare(held_on: "2025-12-31", people: [{ name: "Mia Noyer", attendance: "represented" }])
    follow_redirect!
    expect(inertia.props[:errors]).to include("heldOn" => "La réunion se tient après la fin de l’exercice", "people" => "Dis par qui Mia Noyer se fait représenter")
    expect(DocumentFile.count).to eq(0)
  end

  it "écrit un nom tel quel, sans Markdown ni tableau cassé" do
    prepare(people: [{ name: "Ada | **Pommier**", attendance: "present" }])

    html = Guide::Markdown.new(minutes).document
    expect(html.css("td").map(&:text)).to include("Ada | **Pommier**")
  end

  describe "une SRL" do
    let(:entity) { build_legal_entity(name: "Le Pressoir SRL", form: "srl") }

    it "réunit une assemblée générale, compte les actions et rappelle l'actif net négatif" do
      prepare(people: [{ name: "Ada Pommier", attendance: "present", shares: "60" }, { name: "Léo Prunier", attendance: "excused", shares: "40" }])

      expect(minutes).to include("Procès-verbal de l'assemblée générale ordinaire", "Actions présentes ou représentées : 60 sur 100.",
                                 "Actif net négatif", "donc pour le 24 juillet 2026")
      expect(minutes).not_to include("Budget 2026", "11:8")
      expect(minutes.split("## 1").last.split("Fait à").last).not_to include("Léo Prunier")
    end
  end

  describe "une société simple" do
    let(:entity) { build_legal_entity(name: "Les Pruniers, société simple", form: "simple_company") }

    it "réunit ses associés, et Claudy ne garde pas leurs noms" do
      prepare

      expect(minutes).to include("Procès-verbal de l'assemblée des associés")
      expect(entity.reload.minutes_defaults.to_json).not_to match(/Pommier|Prunier|Noyer/)
    end
  end

  it "reste fermé à qui n'a pas la Comptabilité" do
    user.update!(access_roles: ["sourcier"])
    prepare

    expect(DocumentFile.count).to eq(0)
  end
end
