require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Epic #239, phase 3 — la page du pôle et son annuaire, côté Organisation.
RSpec.describe "Organisation — pôles", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "pole@les4sources.be", password: "password123") }
  let!(:parent) { Team.create!(name: "Pôle Accueil", kind: "economic") }
  let!(:team) { Team.create!(name: "Pôle Cuisine", kind: "analytic", parent: parent, analytic_code: "CUI") }
  let!(:human) { Human.create!(name: "Stéphanie", email: "steph@les4sources.be", status: "active") }
  let!(:membership) { TeamMembership.create!(team: team, human: human, role: "referent") }

  before { sign_in user }

  def accounts = inertia.props[:accounts]

  describe "l'annuaire" do
    it "liste les pôles en cartes qui mènent à leur page" do
      get organisation_teams_path

      expect_inertia.to render_component("organisation/teams")
      expect(inertia.props[:teams].pluck("name")).to eq(["Pôle Accueil", "Pôle Cuisine"])
      expect(inertia.props[:teams].last).to include("url" => team_path(team), "parent" => "Pôle Accueil", "referents" => ["Stéphanie"])
    end

    it "montre sur chaque carte le résultat de l'année et le budget" do
      TeamBudget.create!(team: team, year: Date.current.year, expense_cents: 100_000)

      get organisation_teams_path

      expect(inertia.props[:year]).to eq(Date.current.year)
      expect(inertia.props[:teams].last["snapshot"]).to eq("netCents" => 0, "budgetPercent" => 0, "toValidateCount" => 0)
    end
  end

  describe "la page du pôle" do
    # Erreur 500 en prod sur /teams/4 (2026-11-19) : un membre passé inactif
    # garde son adhésion, mais le scope par défaut de Human le cache.
    it "s'affiche quand un membre est passé inactif, sans le montrer" do
      partie = Human.create!(name: "Ancienne Membre", status: "active")
      TeamMembership.create!(team: team, human: partie, role: "referent")
      partie.update!(status: "inactive")

      get team_path(team)
      expect(inertia.props[:members].map { |member| member["person"]["name"] }).to eq(["Stéphanie"])

      get organisation_teams_path
      expect(inertia.props[:teams].last["referents"]).to eq(["Stéphanie"])
    end

    it "dit qui il est : son type, son parent, ses référent·e·s" do
      get team_path(team)

      expect_inertia.to render_component("teams/show")
      expect(inertia.props[:team]).to include("name" => "Pôle Cuisine", "kind" => "Pôle analytique", "analyticCode" => "CUI",
                                              "parent" => { "name" => "Pôle Accueil", "url" => team_path(parent) })
      expect(inertia.props[:members].sole).to include("referent" => true)

      get team_path(parent)
      expect(inertia.props[:team]["children"].pluck("name")).to eq(["Pôle Cuisine"])
    end

    it "se range sous Organisation, pas sous Paramètres" do
      get team_path(team)

      expect(response.body).to include("subnav-organisation")
      expect(response.body).not_to include("subnav-settings")
    end

    it "montre ses rassemblements et les décisions qui y sont prises" do
      category = GatheringCategory.create!(name: "Collectif", color: "emerald")
      soon = Gathering.create!(name: "Réunion cuisine", gathering_category: category,
                               starts_at: 3.days.from_now, ends_at: 3.days.from_now + 2.hours)
      done = Gathering.create!(name: "Bilan de saison", gathering_category: category,
                               starts_at: 10.days.ago, ends_at: 10.days.ago + 2.hours)
      [soon, done].each { |gathering| gathering.teams << team }
      Decision.create!(title: "On passe au bio", summary: "Adopté à l'unanimité.", taken_at: 10.days.ago, recorded_by: human, gathering: done)

      get team_path(team)

      expect(inertia.props[:gatherings]["upcoming"].sole["name"]).to include("Réunion cuisine")
      expect(inertia.props[:gatherings]["past"].sole["name"]).to include("Bilan de saison")
      expect(inertia.props[:decisions].sole).to include("title" => "On passe au bio")
    end

    it "ouvre sur les comptes de l'année, budget à fixer" do
      get team_path(team)

      expect(accounts).to include("year" => Date.current.year, "currentYear" => true, "budget" => nil)
      expect(accounts["toValidate"]).to include("count" => 0)
      expect(accounts["urls"]["budget"]).to eq(edit_team_budget_path(team, Date.current.year))
    end

    context "le bloc Comptes" do
      let(:entity) { build_legal_entity }
      let!(:fiscal_year) { build_fiscal_year(entity, year: Date.current.year) }
      let(:bank) { build_general_account(code: "550000", name: "Banque", klass: 5, nature: "asset") }
      let(:sales) { build_general_account(code: "700000", name: "Ventes", klass: 7, nature: "revenue") }

      it "affiche produits, charges et résultat de l'année" do
        Accounting::PostDocument.new(
          legal_entity: entity, journal: "sales", entry_date: Date.current.beginning_of_year + 2.months,
          label: "Vente cuisine",
          lines: [{ account: bank, debit_cents: 50_000 },
                  { account: sales, credit_cents: 50_000, team: team }]
        ).run!

        get team_path(team)

        expect(accounts["health"]).to include("kind" => "ok", "label" => "À l'équilibre", "revenueCents" => 50_000, "expenseCents" => 0, "netCents" => 50_000)
        expect(accounts["months"].pluck("revenueCents")).to eq([0, 0, 50_000, *[0] * 9])
      end

      it "rappelle les lignes de trésorerie non affectées, avec le chemin pour qui ouvre la Comptabilité" do
        build_cash_entry(build_cash_account(entity, bank), entry_date: Date.current.beginning_of_year + 1.month)

        user.update!(access_roles: %w[sourcier])
        get team_path(team)
        expect(accounts["gaps"]).to include("pendingCount" => 1)
        expect(accounts["urls"]).to include("unallocated" => nil, "analyticBalance" => nil, "toValidate" => nil)

        user.update!(access_roles: %w[sourcier administratif])
        get team_path(team)
        expect(accounts["urls"]).to include("unallocated" => finance_unallocated_cash_entries_path)
      end

      it "compare le réel au budget de l'année" do
        TeamBudget.create!(team: team, year: Date.current.year, revenue_cents: 1_000_000, expense_cents: 400_000,
                           notes: "Décidé au rassemblement de janvier")

        get team_path(team)

        expect(accounts["budget"]).to include("netCents" => 600_000, "notes" => "Décidé au rassemblement de janvier", "detailed" => false)
      end

      it "suit l'année demandée, et retombe sur l'année en cours quand elle n'a pas de sens" do
        get team_path(team, year: 2024)
        expect(accounts).to include("year" => 2024, "currentYear" => false)

        get team_path(team, year: "n'importe quoi")
        expect(accounts["year"]).to eq(Date.current.year)
      end
    end
  end
end
