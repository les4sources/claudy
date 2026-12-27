require "rails_helper"

# Issue #124 — écran Paramètres > Tarifs.
RSpec.describe "Paramètres > Tarifs", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent@les4sources.be", password: "password123") }
  before do
    sign_in user
    Rates::SeedFromCatalog.new.run
  end

  def row(key) = inertia.props[:groups].flat_map { |group| group["rates"] }.find { |rate| rate["key"] == key }

  describe "GET /rates" do
    it "liste les tarifs groupés par domaine dans le menu paramètres" do
      get rates_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:groups].pluck("name")).to include("Hébergements", "Salles", "Camping & van", "Repas", "Divers")
      expect(response.body).to include("van.per_night")
      # menu secondaire paramètres présent
      expect(response.body).to include("Expériences")
    end

    # Epic #234 phase 2 : les forfaits multi-jours des salles sont des tarifs
    # comme les autres — visibles et éditables dans le groupe « Salles ».
    it "expose les forfaits multi-jours des salles dans le groupe « Salles »" do
      get rates_path

      expect(response.body).to include("hall.petite_salle.cinq_jours")
      expect(response.body).to include("hall_weekend.grande_salle.forfait_weekend")
      expect(response.body).to include("Petite Salle — 5 jours (semaine)")
    end

    it "affiche un montant en euros et un taux en pourcentage" do
      get rates_path

      expect(row("van.per_night")).to include("amountCents" => 1_500, "percent" => false)
      expect(row("deposit.default_rate")).to include("amountCents" => 50, "percent" => true)
    end
  end

  describe "PATCH /rates/:id" do
    let(:van) { Rate.find_by(key: "van.per_night") }

    it "met à jour le montant en convertissant les euros en cents" do
      patch rate_path(van), params: { rate: { amount: "18,50" } }

      expect(response).to redirect_to(rates_path)
      expect(van.reload.amount_cents).to eq(1_850)
      follow_redirect!
      expect(response.body).to include("a été mis à jour")
    end

    it "met à jour un taux en points de pourcentage" do
      deposit = Rate.find_by(key: "deposit.default_rate")
      patch rate_path(deposit), params: { rate: { amount: "30" } }

      expect(deposit.reload.amount_cents).to eq(30)
    end

    it "refuse un montant négatif et laisse le tarif intact" do
      patch rate_path(van), params: { rate: { amount: "-5" } }

      expect(response).to redirect_to(rates_path)
      follow_redirect!
      expect(inertia.props[:errors]["amount"]).to be_present
      expect(van.reload.amount_cents).to eq(1_500)
    end

    it "refuse une saisie non numérique" do
      patch rate_path(van), params: { rate: { amount: "gratuit" } }

      expect(response).to redirect_to(rates_path)
      follow_redirect!
      expect(inertia.props[:errors]["amount"]).to be_present
      expect(van.reload.amount_cents).to eq(1_500)
    end
  end

  # Issue #156 — l'écran gagne une date d'entrée en vigueur et l'historique.
  describe "barèmes datés" do
    let(:van) { Rate.find_by(key: "van.per_night") }

    before { Rates::BackfillVersions.new(dry_run: false).run }

    it "annonce le prix déjà programmé" do
      Rates::UpdateAmount.new(rate: van).run(amount_cents: 1_800, active_from: Date.current + 60)

      get rates_path

      expect(row("van.per_night")).to include("amountCents" => 1_500, "upcoming" => /18.*dès le/)
    end

    it "affiche l'historique des versions d'une clé" do
      Rates::UpdateAmount.new(rate: van).run(amount_cents: 1_800)

      get rates_path

      versions = row("van.per_night")["versions"]
      expect(versions.size).to eq(2)
      expect(versions.first["period"]).to include("depuis le")
    end

    it "édite à la date du jour et change la valeur courante" do
      patch rate_path(van), params: { rate: { amount: "18", active_from: "" } }

      expect(response).to redirect_to(rates_path)
      expect(van.reload.amount_cents).to eq(1_800)
    end

    it "édite à une date future sans toucher à la valeur courante" do
      future = Date.current + 60

      patch rate_path(van), params: { rate: { amount: "20", active_from: future.to_s } }

      expect(response).to redirect_to(rates_path)
      expect(van.reload.amount_cents).to eq(1_500)
      expect(Pricing::Rates.cents("van.per_night", on: future)).to eq(2_000)
      follow_redirect!
      expect(response.body).to include("la valeur actuelle est inchangée")
    end

    it "affiche le groupe Sourciers quand ses clés existent" do
      Rates::SeedSourciers.new.run

      get rates_path

      expect(response.body).to include("Sourciers")
      expect(response.body).to include("pot.swing_share")
    end
  end

  describe "sans authentification" do
    it "redirige vers la connexion" do
      sign_out user
      get rates_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
