require "rails_helper"
require Rails.root.join("spec/support/books_scenario")

# Le rôle « Compta SSI » (Michael, 2026-12-30) : une personne externe lit la
# comptabilité de la SSI, et rien d'autre. Ce que ces specs gardent : aucun
# écran, export, lien ni adresse retouchée à la main ne montre quoi que ce soit
# des autres structures.
RSpec.describe "Compte limité à la comptabilité de la SSI", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers
  include BooksScenario

  # Ce qui n'appartient qu'aux autres structures dans `BooksScenario`.
  FOREIGN_WORDS = ["Fondation", "Domaine SRL", "Énergie", "énergie", "Client belge", "Triodos", "Caisse du domaine", "Poêle", "Dupont", "Martin",
                   "Boulangerie", "Séjour", "Carburant", "Pièce de novembre", "Recette du bar", "Hébergements", "140000", "240000", "Cuisine",
                   "Litige toiture", "Eline"].freeze

  # Les actions ouvertes à ce rôle. En ajouter une ici demande de prouver plus
  # bas qu'elle ne montre que la SSI.
  OPEN_ACTIONS = {
    "finance/accountant_exports" => %w[download show], "finance/amount_details" => %w[entry show], "finance/annual_accounts" => %w[show],
    "finance/cash_entries" => %w[index], "finance/journal_entries" => %w[show], "finance/journals" => %w[index show], "finance/ledger" => %w[export index],
    "finance/purchase_invoices" => %w[index show], "finance/third_party_balance" => %w[index], "finance/trial_balance" => %w[export index]
  }.freeze

  let(:reader) { User.create!(email: "externe@example.test", password: "password123", access_roles: %w[compta_ssi]) }
  let!(:ssi) { LegalEntity.create!(name: "Écolieu SSI", form: "simple_company", vat_regime: "exempt") }

  before do
    travel_to Time.zone.parse("2026-12-22 10:00")
    build_books
    sign_in reader
    # Une première page réussie pose la session : une erreur 404 la perdrait, et
    # les adresses suivantes renverraient à la connexion sans rien prouver.
    get finance_journals_path
  end

  def build_ssi_books
    @ssi_year = build_fiscal_year(ssi, year: 2026)
    accounts[:banque_ssi] = build_general_account(code: "550900", name: "Banque de la SSI")
    accounts[:assurance] = build_general_account(code: "613900", name: "Assurance du bâtiment", klass: 6, nature: "expense")
    accounts[:apport] = build_general_account(code: "100900", name: "Apport des associés", klass: 1, nature: "liability")
    @assureur = ThirdParty.create!(code: "ASS", name: "Assureur wallon", kind: "supplier")
    @ssi_bank = build_cash_account(ssi, accounts[:banque_ssi], name: "Compte à vue SSI")
    build_cash_entry(@ssi_bank, amount_cents: -45_000, entry_date: Date.new(2026, 5, 4), label: "Prime annuelle")
    post_entry = method(:post_ssi)
    post_entry.call(Date.new(2026, 1, 5), "Mise de départ", :banque_ssi, :apport, 500_000, journal: "bank")
    @ssi_entry = post_entry.call(Date.new(2026, 4, 2), "Prime d'assurance", :assurance, :fournisseurs, 45_000, journal: "purchases", party: @assureur)
    @ssi_invoice = invoice_for(ssi, @assureur, :assurance, "SSI-1", 45_000)
  end

  def post_ssi(date, label, debit, credit, cents, journal:, party: nil)
    BooksScenario.instance_method(:post).bind_call(self, ssi, date, label, debit, credit, cents, journal: journal, party: party)
  end

  def invoice_for(entity, party, account, number, cents)
    invoice = PurchaseInvoice.create!(legal_entity: entity, third_party: party, number: number, issued_on: Date.new(2026, 4, 2), total_cents: cents)
    invoice.purchase_invoice_lines.create!(general_account: accounts.fetch(account), amount_cents: cents)
    invoice.reload
  end

  # Un exercice clôturé dont les comptes approuvés portent un compte que le grand
  # livre ne connaît pas, dans la SSI et dans une autre structure.
  def approve_accounts
    reserve = build_general_account(code: "130900", name: "Réserve approuvée de la SSI", klass: 1, nature: "liability")
    loan = build_general_account(code: "174900", name: "Prêt Boulangerie", klass: 1, nature: "liability")
    @approved_year = build_fiscal_year(ssi, year: 2025, status: "closed")
    { @approved_year => reserve, year_2025 => loan }.each do |year, account|
      statement = ApprovedStatement.create!(fiscal_year: year, source: account == loan ? "Fondation" : "Bilan signé")
      statement.approved_balances.create!(general_account: account, balance_cents: -77_700)
    end
  end

  # Le texte d'une réponse, contenu d'un ZIP ou d'un classeur compris.
  def readable_body
    return CGI.unescapeHTML(response.body.dup.force_encoding("UTF-8")) unless response.body.byteslice(0, 2) == "PK"

    Zip::File.open_buffer(StringIO.new(response.body)).map { |entry| "#{entry.name}\n#{entry.get_input_stream.read.force_encoding('UTF-8')}" }.join("\n")
  end

  def expect_nothing_foreign(path)
    body = readable_body
    leaks = FOREIGN_WORDS.select { |word| body.include?(word) }
    expect(leaks).to be_empty, "#{path} montre #{leaks.join(', ')}"
  end

  # Toutes les adresses de Claudy citées dans une page ou un JSON.
  def links_in(value)
    case value
    when Hash then value.values.flat_map { |item| links_in(item) }
    when Array then value.flat_map { |item| links_in(item) }
    when String then value.start_with?("/") && !value.start_with?("//", "/vite", "/rails") ? [value] : []
    else []
    end
  end

  def props_in_response
    return JSON.parse(response.body) if response.media_type == "application/json"

    page = Nokogiri::HTML(response.body).at_css("script[data-page='app']")
    page ? JSON.parse(page.text).fetch("props") : {}
  end

  def followed_links
    years = Array(props_in_response["years"]).filter_map { |year| year["value"] }
    links_in(props_in_response).grep(%r{\A/finance/}) + years.map { |id| finance_download_accountant_export_path(fiscal_year_id: id) }
  end

  def screens
    [finance_journals_path, finance_purchase_invoices_path, finance_cash_entries_path, finance_ledger_path, finance_trial_balance_path,
     finance_third_party_balance_path, finance_annual_accounts_path, finance_annual_accounts_path(detail: "1"), finance_accountant_export_path]
  end

  # Suit chaque lien de chaque écran, exports et détails compris.
  def crawl(from)
    seen = {}
    queue = from.dup
    while (path = queue.shift)
      path = "#{path}1" if path.end_with?("page=") # le numéro s'ajoute à l'écran
      next if seen.key?(path) || path == finance_download_accountant_export_path # complétée par l'exercice choisi

      get path
      seen[path] = response.status
      yield path if block_given?
      queue.concat(followed_links) if response.media_type.in?(%w[text/html application/json])
    end
    seen
  end

  it "ouvre exactement les écrans prévus" do
    Rails.application.eager_load!
    open = BaseController.descendants.reject { |controller| controller.entity_reader_actions.empty? }
    expect(open.to_h { |controller| [controller.controller_path, controller.entity_reader_actions.sort] }).to eq(OPEN_ACTIONS)
  end

  it "borne tout modèle qui porte une structure" do
    Rails.application.eager_load!
    owned = ApplicationRecord.descendants.select { |model| !model.abstract_class? && model.table_exists? && model.column_names.include?("legal_entity_id") }
    expect(Accounting::EntityScope::OWNED).to match_array(owned.map(&:name))
  end

  context "avec des écritures dans la SSI" do
    before { build_ssi_books }

    it "suit tous ses liens sans jamais rien lire des autres structures" do
      seen = crawl(screens) do |path|
        expect(response).to have_http_status(:ok), "#{path} : #{response.status}"
        expect_nothing_foreign(path)
      end

      %w[journaux ledger/export trial_balance/export accountant_export/download detail/ecritures ecritures/ purchases/].each do |fragment|
        expect(seen.keys).to include(a_string_including(fragment)), "Rien suivi vers #{fragment}"
      end
    end

    it "montre bien la SSI" do
      get finance_journals_path
      expect(readable_body).to include("Achats")
      get finance_ledger_path(general_account_id: accounts[:assurance].id)
      expect(readable_body).to include("Assurance du bâtiment", "Prime d'assurance", "Assureur wallon")
      get finance_purchase_invoice_path(@ssi_invoice)
      expect(readable_body).to include("SSI-1", "Assureur wallon")
      get finance_cash_entries_path
      expect(readable_body).to include("Prime annuelle")
      get finance_download_accountant_export_path(fiscal_year_id: @ssi_year.id)
      expect(readable_body).to include("Mise de départ", "Assureur wallon")
    end

    # La borne s'ajoute aux conditions d'une association, elle ne les remplace pas.
    it "suit chaque association vers le bon enregistrement" do
      couvreur = ThirdParty.create!(code: "COU", name: "Couvreur wallon", kind: "supplier")
      roof = invoice_for(ssi, couvreur, :achats, "SSI-2", 9_900)
      post_ssi(Date.new(2026, 6, 1), "Toit", :achats, :fournisseurs, 9_900, journal: "purchases", party: couvreur)

      Accounting::EntityScope.new(forms: %w[simple_company]).within do
        expect(PurchaseInvoice.find(roof.id).third_party).to eq(couvreur)
        expect(PurchaseInvoice.find(roof.id).purchase_invoice_lines.first.general_account).to eq(accounts[:achats])
        expect(PurchaseInvoice.find(@ssi_invoice.id).third_party).to eq(@assureur)
        expect(JournalEntry.find(@ssi_entry.id).journal_lines.map(&:general_account)).to contain_exactly(accounts[:assurance], accounts[:fournisseurs])
        expect(JournalLine.where(third_party: couvreur).first.third_party).to eq(couvreur)
      end

      get finance_purchase_invoice_path(roof)
      expect(inertia.props.deep_stringify_keys["invoice"]).to include("supplier" => "Couvreur wallon")
    end

    it "lit les comptes approuvés de la SSI en entier, et aucun autre" do
      approve_accounts

      crawl([finance_annual_accounts_path(fiscal_year_id: @approved_year.id), finance_annual_accounts_path(fiscal_year_id: @approved_year.id, detail: "1")]) do |path|
        # Un journal sans écriture en 2025 ramène à la liste des journaux.
        empty_journal = response.redirect? && response.location.include?(finance_journals_path)
        expect(response.status == 200 || empty_journal).to be(true), "#{path} : #{response.status}"
        expect_nothing_foreign(path)
      end
      get finance_annual_accounts_path(fiscal_year_id: @approved_year.id, detail: "1")
      expect(readable_body).to include("Réserve approuvée de la SSI", "77700", "Bilan signé")
    end

    it "répond 404 à l'identifiant d'une pièce d'une autre structure" do
      foreign = invoice_for(foundation, fournisseur, :energie, "ENE-1", 60_000)
      entry = JournalEntry.find_by!(legal_entity: foundation, label: "Facture d'énergie")
      period = { du: "2026-01-01", au: "2026-12-31" }

      [finance_purchase_invoice_path(foreign), finance_journal_entry_path(entry), finance_amount_detail_entry_path(entry),
       finance_annual_accounts_path(fiscal_year_id: year_2025.id), finance_annual_accounts_path(fiscal_year_id: year_2025.id, format: :csv),
       finance_download_accountant_export_path(fiscal_year_id: year_2026.id), finance_amount_detail_path("ecritures", comptes: accounts[:energie].id, **period),
       finance_amount_detail_path("ecritures", tiers: fournisseur.id, **period), finance_amount_detail_path("ecritures", pole: cuisine.id, **period),
       finance_amount_detail_path("tresorerie", releve: statement.id, **period)].each do |path|
        expect { get path }.to raise_error(ActiveRecord::RecordNotFound), "#{path} s'ouvre"
      end
    end

    it "n'obéit pas à une structure, un compte ou un tiers étranger glissé dans l'adresse" do
      period = { from: "2025-01-01", to: "2026-12-31" }
      year = { from: "2026-01-01", to: "2026-12-31" }
      foreign = [foundation, srl].map { |entity| { legal_entity_id: entity.id } }

      paths = foreign.flat_map do |filter|
        [finance_journals_path(filter), finance_journal_path("purchases", filter.merge(period)), finance_journal_path("sales", filter.merge(period)),
         finance_purchase_invoices_path(filter), finance_cash_entries_path(filter), finance_trial_balance_path(filter.merge(period)),
         finance_ledger_path(filter.merge(period, general_account_id: accounts[:energie].id)), finance_ledger_path(filter.merge(period, third_party_id: fournisseur.id)),
         finance_third_party_balance_path(filter), finance_export_trial_balance_path(filter.merge(year)), finance_export_ledger_path(filter.merge(year)),
         finance_export_ledger_path(filter.merge(year, general_account_id: accounts[:energie].id)), finance_accountant_export_path(fiscal_year_id: year_2026.id),
         finance_amount_detail_path("ecritures", structures: filter[:legal_entity_id], du: "2025-01-01", au: "2026-12-31"),
         finance_amount_detail_path("ecritures", par: "tiers", colonne: "solde", du: "2025-01-01", au: "2026-12-31"),
         finance_amount_detail_path("ecritures", par: "pole", comptes: [accounts[:energie].id, accounts[:bar].id].join(","), du: "2025-01-01", au: "2026-12-31")]
      end
      paths += [finance_journal_path("bank-#{bank.id}"), finance_cash_entries_path(cash_account_id: bank.id), finance_cash_entries_path(q: "Dupont"),
                finance_purchase_invoices_path(q: "verte"), finance_purchase_invoices_path(third_party_id: fournisseur.id),
                finance_amount_detail_path("tresorerie", comptes: [bank.id, cash.id].join(","), statut: "toutes")]

      paths.each do |path|
        begin
          get path
        rescue ActiveRecord::RecordNotFound
          next # un 404 en production
        end
        expect(response.status).to be_in([200, 302]), "#{path} : #{response.status}"
        expect(response.location.to_s).not_to include("sign_in")
        # La recherche tapée revient dans son champ : ce n'est pas une donnée.
        expect_nothing_foreign(path) unless path.include?("q=Dupont")
      end
      get finance_cash_entries_path(q: "Dupont")
      expect(readable_body).not_to include("Virement Dupont")
    end

    it "ne donne ni l'auteur d'une écriture, ni les échanges de l'équipe sur une facture" do
      @ssi_entry.update_columns(posted_by_id: User.create!(email: "gaelle@example.test", password: "password123").id) if @ssi_entry.has_attribute?(:posted_by_id)
      @ssi_invoice.comments.create!(author: User.create!(email: "equipe@example.test", password: "password123"), body: "À vérifier entre nous")
      @ssi_invoice.update_columns(notes: "À vérifier entre nous")

      get finance_journal_entry_path(@ssi_entry)
      expect(readable_body).not_to include("gaelle@example.test")
      get finance_purchase_invoice_path(@ssi_invoice)
      expect(readable_body).not_to include("À vérifier entre nous")
    end

    it "ne borne pas un compte qui tient toute la Comptabilité" do
      reader.update!(access_roles: %w[administratif compta_ssi])
      get finance_ledger_path(general_account_id: accounts[:energie].id)
      expect(readable_body).to include("Énergie", "Facture d'énergie")
    end

    it "borne aussi un Sourcier qui n'a pas la Comptabilité" do
      reader.update!(access_roles: %w[sourcier compta_ssi])
      get finance_ledger_path(general_account_id: accounts[:energie].id)
      expect(readable_body).not_to include("Facture d'énergie", "Triodos")
      get finance_accounting_path
      expect(response).to be_redirect
    end
  end

  it "reste lisible quand la SSI n'a encore rien" do
    crawl(screens) do |path|
      expect(response).to have_http_status(:ok), "#{path} : #{response.status}"
      expect_nothing_foreign(path)
    end
  end

  # Toute route derrière le contrôle d'accès, demandée pour de vrai.
  it "ferme tout le reste de Claudy, en lecture comme en écriture" do
    Rails.application.eager_load!
    routes = Rails.application.routes.routes.filter_map do |route|
      name = route.defaults[:controller]
      controller = "#{name}_controller".camelize.safe_constantize if name
      next unless controller && controller < AccessControl && route.verb.present?
      next if route.verb == "GET" && OPEN_ACTIONS.fetch(name, []).include?(route.defaults[:action])

      values = route.required_parts.index_with { |part| route.requirements[part] == /\d{4}-\d{2}/ ? "2026-11" : "1" }
      [route.verb.downcase.split("|").first, route.format(values), "#{name}##{route.defaults[:action]}"]
    rescue ActionController::UrlGenerationError
      nil
    end
    expect(routes.size).to be > 400

    opened = routes.uniq.filter_map do |verb, path, action|
      public_send(verb, path)
      closed = response.status == 403 || (response.redirect? && response.location.end_with?(finance_journals_path))
      "#{verb.upcase} #{path} (#{action}) : #{response.status}" unless closed 
    rescue ActionController::RoutingError, AbstractController::ActionNotFound
      nil # une adresse que ses contraintes refusent, une route sans action
    end
    expect(opened).to be_empty, opened.join("\n")
  end

  it "ne montre que ses écrans dans les menus" do
    get root_path
    expect(response).to redirect_to(finance_journals_path)
    follow_redirect!

    expect(sidebar.pluck("label")).to eq(["Comptabilité"])
    expect(subnav_labels(:accounting)).to contain_exactly("Achats", "Journal de trésorerie", "Grand livre", "Journaux", "Balance", "Balance tiers", "Comptes annuels", "Export comptable")
    expect(shell).to include("searchUrl" => nil, "messenger" => false)
  end

  it "ne lui ouvre pas le connecteur Claude, même si son adresse y est autorisée" do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("MCP_ALLOWED_EMAILS", "").and_return(reader.email)
    expect(Mcp.allowed?(reader)).to be(false)
  end
end
