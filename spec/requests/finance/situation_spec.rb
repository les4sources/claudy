require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Situation financière (Michael, 2026-11-12, sortie de la Comptabilité) : la
# page du collectif des administrateurs. Les structures côte à côte, trois
# horizons, puis ce qu'il faut trancher ensemble ; `?entity=` zoome sur une
# seule. Réservée aux Sourciers, nouvelle interface seulement.
RSpec.describe "Situation financière", type: :request do
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "compta-v2@les4sources.be", password: "password123", new_interface: true) }
  let(:fondation) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:bank) { build_general_account(code: "550000", name: "Banque") }

  around { |example| travel_to(Time.zone.local(2026, 10, 30, 10)) { example.run } }
  before { sign_in user }

  def props = inertia.props

  def health(entity) = props[:healths].find { |row| row["id"] == entity.id }

  def figure(list, key) = list.find { |row| row["key"] == key }

  def anchor!(cash_account, cents, on: Date.current - 1)
    import = CodaImport.create!(filename: "#{cash_account.name}.cod", sha256: SecureRandom.hex(32), content: "x")
    CodaStatement.create!(coda_import: import, cash_account: cash_account, sequence_number: "1", period_year: on.year,
                          old_balance_cents: 0, new_balance_cents: cents, new_balance_date: on)
  end

  it "montre chaque structure côte à côte, sur trois horizons, et ce qu'il faut trancher" do
    anchor!(build_cash_account(fondation, bank, name: "Triodos"), 1_000_000)
    srl = build_legal_entity(name: "Domaine d'Ahinvaux SRL", form: "srl")
    build_legal_entity(name: "Écolieu", form: "simple_company")
    anchor!(build_cash_account(srl, bank, name: "Beobank"), 210_000)
    pret = build_general_account(code: "174006", name: "Prêt CT Muriel", klass: 1, nature: "liability")
    ventes = build_general_account(code: "700000", name: "Ventes", klass: 7, nature: "revenue")
    achats = build_general_account(code: "610000", name: "Services", klass: 6, nature: "expense")
    build_fiscal_year(fondation)
    post_simple_entry(entity: fondation, debit_account: bank, credit_account: pret, amount_cents: 200_000)
    post_simple_entry(entity: fondation, debit_account: bank, credit_account: ventes, amount_cents: 500_000)
    post_simple_entry(entity: fondation, debit_account: achats, credit_account: bank, amount_cents: 700_000)

    get finance_situation_path

    expect_inertia.to render_component("finance/situation/show")
    expect(props[:focused]).to be(false)
    expect(props[:entities].pluck("label")).to eq(["Toutes", "Fondation", "SRL", "Société simple"])
    expect(props[:healths].size).to eq(3)

    foundation = health(fondation)
    expect(foundation["status"]).to eq("kind" => "ok", "label" => "Peut dépenser")
    expect(figure(foundation["today"], "balance")["value"]).to eq("10 000 €")
    expect(figure(foundation["today"], "result")).to include("label" => "Résultat depuis le 1er janvier", "value" => "−2 000 €", "negative" => true)
    expect(figure(foundation["today"], "owed")["value"]).to eq("2 000 €")
    expect(foundation["soon"]["chart"]).to include("empty" => false, "lowest" => be_present)
    expect(figure(foundation["later"], "loans")["notes"].join).to include("2 000 € à court terme")
    expect(figure(foundation["later"], "next-budget")).to include("label" => "Budget 2027", "value" => "À préparer")

    # Sans compte suivi ni exercice, la carte le dit au lieu d'inventer.
    ecolieu = props[:healths].last
    expect(ecolieu["status"]["label"]).to eq("Pas suivie ici")
    expect(ecolieu["phrase"].first).to include("ne suit encore aucun compte bancaire")
    expect(figure(ecolieu["today"], "result")).to include("value" => nil, "notes" => [a_string_including("le comptable les tient")])
    expect(ecolieu["soon"]["chart"]).to be_nil

    signals = props[:signals].pluck("text")
    expect(signals).to include(a_string_including("a dépensé 2 000 € de plus qu'elle n'a reçu"))
    expect(signals).to include(a_string_including("doit encore 2 000 € à 1 prêteur à court terme"))
    expect(signals).to include(a_string_including("Aucun compte bancaire de Écolieu"))
    expect(signals).to include(a_string_including("Pas encore de budget 2027"))

    expect(props[:glossary].pluck("word")).to include("Ce qu’elle vaut", "Mouvement pas classé")
    expect(props[:guide]["purpose"]).to include("page des administrateurs")
    expect(props[:reliability]["text"]).to include("Aucun mois arrêté")
  end

  it "dit jusqu'où les chiffres sont fiables : le dernier mois arrêté, ce qui reste à classer" do
    anchor!(build_cash_account(fondation, bank, name: "Triodos"), 500_000)
    MonthClosing.create!(period_month: Date.new(2026, 9, 1), closed_at: Time.current, closed_by: "test")

    get finance_situation_path

    expect(props[:reliability]["text"]).to include("Chiffres arrêtés au 30 septembre 2026")
  end

  it "met les retards légaux en tête de ce qu'il faut trancher" do
    anchor!(build_cash_account(fondation, bank, name: "Triodos"), 500_000)
    tva = ComplianceObligation.create!(legal_entity: fondation, title: "Déclaration TVA", payment: false,
                                       frequency: "yearly", first_due_on: Date.current - 5)
    ComplianceDeadline.create!(compliance_obligation: tva, period_start: Date.current.beginning_of_year,
                               due_on: Date.current - 5)

    get finance_situation_path

    expect(props[:signals].first).to include("level" => "no", "text" => a_string_including("1 obligation légale de Fondation Les 4 Sources en retard : Déclaration TVA"))
    expect(health(fondation)["soon"]["deadlines"].first)
      .to include("title" => "Déclaration TVA — 2026", "late" => true, "date" => "25 octobre", "status" => include("label" => "En retard"))
  end

  it "zoome sur une structure : ses chiffres, le calcul, ses échéances seulement" do
    srl = build_legal_entity(name: "Marco & Vespucci SRL", form: "srl")
    anchor!(build_cash_account(fondation, bank, name: "Triodos"), 500_000)
    anchor!(build_cash_account(srl, bank, name: "Beobank"), 210_000)
    assurance = ComplianceObligation.create!(legal_entity: fondation, title: "Assurance incendie", payment: true,
                                             frequency: "yearly", first_due_on: Date.current + 10)
    ComplianceDeadline.create!(compliance_obligation: assurance, period_start: Date.current.beginning_of_year,
                               due_on: Date.current + 10)

    get finance_situation_path
    expect(health(fondation)["soon"]["deadlines"].pluck("title")).to eq(["Assurance incendie — 2026"])

    get finance_situation_path(entity: srl.id)

    expect(props[:focused]).to be(true)
    expect(props[:over]).to include("Marco & Vespucci SRL")
    expect(props[:entities].find { |row| row["current"] }["label"]).to eq("SRL")
    expect(props[:healths].pluck("id")).to eq([srl.id])
    expect(figure(health(srl)["today"], "balance")["value"]).to eq("2 100 €")
    expect(health(srl)["calculation"]["rows"].pluck("label")).to include("Marge", "− Prêts reçus à rendre (hors long terme)")
    expect(health(srl)["soon"]["deadlines"]).to be_empty
  end

  # La liste derrière un montant : son total est celui du verdict.
  describe "le détail d'un montant" do
    let(:customer) { Customer.create!(first_name: "Jeanne", last_name: "Exemple", email: "jeanne@example.test") }

    before { anchor!(build_cash_account(fondation, bank, name: "Triodos"), 1_000_000) }

    def detail(part)
      get finance_situation_path(detail: part, structure: fondation.id),
          headers: { "X-Inertia" => "true", "X-Inertia-Partial-Component" => "finance/situation/show",
                     "X-Inertia-Partial-Data" => "detail", "X-Inertia-Version" => InertiaRails.configuration.version.to_s }
      response.parsed_body.dig("props", "detail")
    end

    def labels(list) = list["groups"].flat_map { |group| group["rows"].pluck("label") }

    it "ne se charge pas avec la page" do
      get finance_situation_path(detail: "incoming", structure: fondation.id)

      expect(props).not_to have_key(:detail)
    end

    it "à encaisser : les séjours en retard, puis ceux à venir" do
      stay = lambda do |arrival, cents|
        Stay.create!(customer: customer, arrival_date: arrival, departure_date: arrival + 2, total_amount_cents: cents,
                     payment_status: "pending", status: "confirmed")
      end
      coming = stay.call(Date.current + 10, 60_000)
      late = stay.call(Date.current - 60, 20_000)
      stay.call(Date.current + 200, 99_000)

      list = detail("incoming")

      expect(list["totalCents"]).to eq(80_000)
      expect(list["groups"].flat_map { |group| group["rows"].pluck("url") }).to eq([stay_path(late), stay_path(coming)])
      expect(list["groups"].first["rows"].first).to include("stay" => true, "when" => "En retard")
    end

    it "à payer : rangé par nature" do
      RecurringExpense.create!(legal_entity: fondation, label: "Loyer", amount_cents: 50_000, frequency: "monthly",
                               first_due_on: Date.current + 1)
      Liability.create!(legal_entity: fondation, label: "Arriéré télécom", retained_cents: 20_000)

      list = detail("outgoing")

      expect(list["groups"].pluck("label")).to eq(["Charges fixes", "Dettes et litiges sans facture"])
      expect(labels(list)).to include("Loyer", "Arriéré télécom")
      expect(list["totalCents"]).to eq(list["groups"].pluck("totalCents").sum)
    end

    it "les dettes après l'horizon : une ligne par dette" do
      Liability.create!(legal_entity: fondation, label: "Taxe", retained_cents: 1_200_000, expected_on: Date.current + 20, installments: 6)

      list = detail("liabilities_later")

      expect(list["totalCents"]).to eq(600_000)
      expect(list["groups"].first["rows"].first["when"]).to eq("3 mensualités, du 19 février 2027 au 19 avril 2027")
    end

    it "les prêts à rendre, sans ceux à long terme" do
      build_fiscal_year(fondation)
      short = build_general_account(code: "174004", name: "Prêt court terme", klass: 1, nature: "liability")
      long = build_general_account(code: "174001", name: "Certificat immobilier", klass: 1, nature: "liability")
      long.update!(long_term: true)
      post_simple_entry(entity: fondation, debit_account: bank, credit_account: short, amount_cents: 500_000)
      post_simple_entry(entity: fondation, debit_account: bank, credit_account: long, amount_cents: 7_500_000)

      list = detail("loans")

      expect(list["groups"].pluck("label")).to eq(["174004 Prêt court terme"])
      expect(list["intro"]).to include("Les prêts à long terme (75 000 €) n’y sont pas")
      expect(list["totalCents"]).to eq(500_000)
    end

    it "ignore une partie inconnue" do
      expect(detail("balance")).to be_nil
    end
  end

  describe "accès" do
    it "est fermée à l'Administratif qui n'est pas Sourcier" do
      user.update!(access_roles: %w[administratif])

      get finance_situation_path

      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to eq(AccessControl::NO_ACCESS)
    end

    it "mène le Sourcier qui ouvre la Comptabilité vers la Situation, en gardant la structure" do
      user.update!(access_roles: %w[sourcier])

      get finance_accounting_path(entity: fondation.id)

      expect(response).to redirect_to(finance_situation_path(entity: fondation.id))
    end

    it "ne montre au Sourcier que des liens qu'il peut ouvrir" do
      user.update!(access_roles: %w[sourcier])
      anchor!(build_cash_account(fondation, bank, name: "Triodos"), 500_000)

      get finance_situation_path(entity: fondation.id)

      expect(response).to have_http_status(:ok)
      paths = props.except(:shell).to_json.scan(%r{"(/finance/[^"]*)"}).flatten
      expect(paths).not_to be_empty
      expect(paths.reject { |path| path.start_with?(finance_situation_path) }).to eq([])
    end
  end
end
