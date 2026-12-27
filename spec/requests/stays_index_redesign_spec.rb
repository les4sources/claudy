require "rails_helper"

# La liste des séjours (Michael 2026-07-26), en React depuis 2026-12-27 :
# catégorie modifiable sur place, recherche sur toute la période, trimestres,
# reste dû et composition de chaque séjour.
RSpec.describe "Index Séjours — le tableau", type: :request, inertia: true do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent-refonte@les4sources.be", password: "password123") }
  before { sign_in user }

  def liste(**params)
    get stays_path(status: "all", **params)
    expect(response).to have_http_status(:ok)
    inertia.props
  end

  def noms(**params) = liste(**params)[:stays].map { |stay| stay["name"] }

  def create_stay(email:, status: "pending", total_cents: 0, first: "Jean", last: "Test", notes: nil, category: nil)
    customer = Customer.create!(email: email, first_name: first, last_name: last)
    # Ancré dans le trimestre COURANT : c'est la page ouverte par défaut depuis
    # le passage à la pagination trimestrielle. `Date.today + 5` pouvait basculer
    # dans le trimestre suivant selon le jour d'exécution.
    debut = Date.today.beginning_of_quarter
    Stay.create!(customer: customer, source: "manual", status: status, category: category,
                 internal_notes: Stays::InternalNote.to_html(notes).presence,
                 arrival_date: debut + 5, departure_date: debut + 7,
                 total_amount_cents: total_cents)
  end

  describe "catégorie modifiable sur place" do
    let!(:stay) { create_stay(email: "cat@example.com", category: "family") }

    it "donne la catégorie de la ligne, son adresse et tous les choix" do
      props = liste
      expect(props[:stays].sole).to include("category" => "family", "categoryUrl" => update_category_stay_path(stay))
      expect(props[:categories]).to include({ "value" => "family", "label" => "Famille" }, { "value" => "couple", "label" => "Couple" })
    end

    it "revient à la liste filtrée après le changement" do
      patch update_category_stay_path(stay), params: { from: "index", stay: { category: "wedding" } },
                                             headers: { "Referer" => stays_url(status: "all", quarter: 2) }

      expect(response).to redirect_to(stays_url(status: "all", quarter: 2))
      expect(flash[:notice]).to eq("Catégorie mise à jour.")
      expect(stay.reload.category).to eq("wedding")
    end

    it "permet de retirer la catégorie (valeur vide)" do
      patch update_category_stay_path(stay), params: { from: "index", stay: { category: "" } }

      expect(stay.reload.category).to be_nil
    end

    it "refuse une catégorie hors liste" do
      patch update_category_stay_path(stay), params: { from: "index", stay: { category: "pas_une_categorie" } }

      expect(response).to redirect_to(stays_path)
      expect(flash[:alert]).to include("Catégorie invalide")
      expect(stay.reload.category).to eq("family")
    end

    # La fiche séjour utilise la même route sans `from`.
    it "reste sur la fiche quand l'appel ne vient pas de la liste" do
      patch update_category_stay_path(stay), params: { stay: { category: "retreat" } }
      expect(response).to redirect_to(stay_path(stay))
    end
  end

  # Le canal d'attribution est du bruit (présent sur chaque ligne) ; la
  # PLATEFORME, elle, change la façon de traiter la réservation.
  it "dit la plateforme d'une réservation Airbnb, rien pour une directe" do
    create_stay(email: "direct@example.com", first: "Direct")
    ota = create_stay(email: "ota@example.com", first: "Ota")
    booking = Booking.create!(firstname: "T", from_date: ota.arrival_date, to_date: ota.departure_date, adults: 2, platform: "airbnb")
    StayItem.create!(stay: ota, bookable: booking)

    expect(liste[:stays].to_h { |stay| [stay["name"], stay["platform"]] }).to eq("Direct Test" => nil, "Ota Test" => "airbnb")
  end

  describe "trimestres" do
    let(:trimestre) { Date.today.beginning_of_quarter }
    let(:numero)    { ((trimestre.month - 1) / 3) + 1 }

    before do
      create_stay(email: "ici@example.com", first: "Dans", last: "Trimestre")
      create_stay(email: "ailleurs@example.com", first: "Autre", last: "Trimestre")
        .update_columns(arrival_date: trimestre + 1.year, departure_date: trimestre + 1.year + 1.day)
    end

    it "n'affiche que le trimestre courant" do
      expect(noms).to eq(["Dans Trimestre"])
    end

    # On ne sait pas d'avance dans quel trimestre tombe ce qu'on cherche.
    it "cherche sur TOUTE la période, sans sélecteur de trimestre" do
      expect(noms(q: "Autre Trimestre")).to eq(["Autre Trimestre"])
      expect(inertia.props[:period]).to be_nil
    end

    it "propose les quatre trimestres de l'année, compte leurs séjours et éteint les vides" do
      period = liste[:period]
      quarters = period["quarters"]

      expect(period["year"]).to eq(trimestre.year)
      expect(quarters.map { |quarter| quarter["label"] }).to eq(["Janvier à mars", "Avril à juin", "Juillet à septembre", "Octobre à décembre"])
      expect(quarters[numero - 1]).to include("current" => true, "count" => 1, "disabled" => false)
      expect(quarters.reject { |quarter| quarter["current"] }).to all(include("count" => 0, "disabled" => true))
    end

    it "passe d'une année à l'autre et propose de revenir à aujourd'hui" do
      period = liste[:period]
      expect(period["today"]).to be_nil

      get period["next"]
      expect(inertia.props[:stays].map { |stay| stay["name"] }).to eq(["Autre Trimestre"])
      expect(inertia.props[:period]["today"]).to be_present
    end
  end

  describe "mois" do
    let(:trimestre) { Date.today.beginning_of_quarter }

    it "range chaque séjour sous son mois, l'année en clair" do
      create_stay(email: "un@example.com")
      create_stay(email: "deux@example.com").update_columns(arrival_date: trimestre + 1.month + 2, departure_date: trimestre + 1.month + 4)

      expect(liste[:stays].map { |stay| stay["month"] })
        .to eq([trimestre, trimestre + 1.month].map { |month| I18n.l(month, format: "%B %Y").upcase_first })
    end

    # Un séjour sans date (import) n'appartient à aucun trimestre : il doit
    # quand même rester visible.
    it "isole les séjours sans date d'arrivée" do
      create_stay(email: "sansdate@example.com").update_columns(arrival_date: nil, departure_date: nil)
      expect(liste[:stays].sole["month"]).to eq("Sans date d’arrivée")
    end
  end

  # Depuis une liste de séjours, un nom ouvre le séjour, pas la fiche client.
  it "mène à la fiche du séjour" do
    stay = create_stay(email: "nom@example.com")
    expect(liste[:stays].sole["url"]).to eq(stay_path(stay))
  end

  describe "recherche" do
    let!(:alice) { create_stay(email: "alice@example.com", first: "Alice", last: "Durand") }

    before { create_stay(email: "bruno@example.com", first: "Bruno", last: "Martin", notes: "Vient avec un chien") }

    it "filtre sur le nom du client" do
      expect(noms(q: "Durand")).to eq(["Alice Durand"])
    end

    it "filtre sur un mot de la note interne" do
      expect(noms(q: "chien")).to eq(["Bruno Martin"])
    end

    it "annonce l'absence de résultat sans casser la page" do
      expect(noms(q: "zorglub-introuvable")).to eq([])
    end

    it "trouve un séjour d'un AUTRE trimestre que celui affiché" do
      alice.update_columns(arrival_date: Date.today - 200, departure_date: Date.today - 198)
      expect(noms(q: "Durand")).to eq(["Alice Durand"])
    end
  end

  it "éteint la ligne d'un séjour annulé" do
    create_stay(email: "conf@example.com", first: "Oui", status: "confirmed")
    create_stay(email: "canc@example.com", first: "Non", status: "canceled")
    expect(liste[:stays].to_h { |stay| [stay["name"], stay["canceled"]] }).to eq("Oui Test" => false, "Non Test" => true)
  end

  describe "montant" do
    let!(:stay) { create_stay(email: "solde@example.com", total_cents: 20_000) }

    it "dit ce qu'il reste à payer" do
      expect(liste[:stays].sole).to include("totalCents" => 20_000, "dueCents" => 20_000, "settled" => false)
    end

    it "dit quand tout est encaissé" do
      Payment.create!(stay: stay, amount_cents: 20_000, status: "paid", payment_method: "transfer")
      expect(liste[:stays].sole).to include("dueCents" => 0, "settled" => true)
    end
  end

  it "dit ce que contient le séjour" do
    vide = create_stay(email: "vide@example.com", first: "Vide")
    plein = create_stay(email: "compo@example.com", first: "Plein")
    booking = Booking.create!(firstname: "T", from_date: vide.arrival_date, to_date: vide.departure_date, adults: 2)
    StayItem.create!(stay: plein, bookable: booking)

    expect(liste[:stays].to_h { |stay| [stay["name"], stay["composition"]] }).to eq("Vide Test" => [], "Plein Test" => ["lodging"])
  end
end
