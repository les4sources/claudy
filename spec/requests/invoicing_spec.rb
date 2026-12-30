require "rails_helper"

# Poste de travail FACTURATION (Michael 2026-07-26) — remplace
# « Comptabilité / Tableau de bord ». Une seule file normalisée pour les deux
# modèles facturables (Booking + SpaceBooking), et le passage « à fournir » →
# « envoyée » sans quitter la page.
RSpec.describe "Facturation (/invoicing)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-factu@les4sources.be", password: "password123") }
  before { sign_in user }

  def props = inertia.props

  def labels(list) = props[list].pluck("label")

  def queued = labels(:past) + labels(:upcoming)

  def booking(invoice_status:, group: "Groupe héb.", price_cents: 15_000, tier: nil,
              status: "confirmed", from_date: Date.today + 3)
    Booking.create!(firstname: "T", group_name: group, adults: 2,
                    from_date: from_date, to_date: from_date + 2,
                    status: status, invoice_status: invoice_status,
                    price_cents: price_cents, tier: tier)
  end

  def space_booking(invoice_status:, group: "Groupe espace", price_cents: 8_000, tier: nil,
                    status: "confirmed", from_date: Date.today + 3)
    SpaceBooking.create!(firstname: "T", group_name: group,
                         from_date: from_date, to_date: from_date + 2,
                         status: status, invoice_status: invoice_status,
                         price_cents: price_cents, tier: tier)
  end

  def stay(invoice_status:, status: "confirmed", first_name: "Fanny")
    customer = Customer.create!(email: "#{first_name.parameterize}@example.com", first_name: first_name, last_name: "Séjour")
    Stay.create!(customer: customer, source: "manual", status: status,
                 arrival_date: Date.today + 3, departure_date: Date.today + 5,
                 total_amount_cents: 45_000, invoice_status: invoice_status)
  end

  describe "garde Devise" do
    it "redirige un visiteur non authentifié" do
      sign_out user
      get invoicing_path
      expect(response).to redirect_to("/users/sign_in")
    end
  end

  describe "file « à fournir »" do
    it "réunit hébergements ET espaces dans une seule file" do
      booking(invoice_status: "requested", group: "Chorale de Dinant")
      space_booking(invoice_status: "requested", group: "Fanfare communale")

      get invoicing_path
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("invoicing/index")
      expect(queued).to contain_exactly("Chorale de Dinant", "Fanfare communale")
      expect(props[:upcoming].pluck("kind")).to contain_exactly("Hébergement", "Espaces")
    end

    it "n'affiche pas les factures non requises" do
      booking(invoice_status: "on", group: "Pas concerné")
      get invoicing_path
      expect(queued).to be_empty
    end

    # Michael, 2026-12-30 : Solidarcité, facturée sur son séjour, restait
    # réclamée par la demande de son ancienne réservation d'hébergement.
    it "ne réclame plus une réservation dont le séjour est déjà facturé" do
      facture = stay(invoice_status: "sent")
      facture.stay_items.create!(bookable: booking(invoice_status: "requested"))
      a_facturer = stay(invoice_status: nil, first_name: "Paul")
      a_facturer.stay_items.create!(bookable: space_booking(invoice_status: "requested"))

      get invoicing_path

      expect(queued).to eq(["Paul Séjour"])
    end

    it "signale une ligne sans montant — la facture ne peut pas être émise" do
      booking(invoice_status: "requested", group: "Sans prix", price_cents: 0)
      get invoicing_path
      expect(props[:upcoming].first["amountCents"]).to be_nil
    end

    # Une réservation annulée ne se facture pas (Michael 2026-09-06) : la file
    # affichait des séjours annulés comme du travail à faire. Les deux
    # orthographes de l'annulation sont couvertes (cf. `Invoicing::Queue::CANCELED_STATUSES`).
    it "n'affiche pas les réservations annulées, quel que soit le modèle" do
      booking(invoice_status: "requested", group: "Hébergement annulé", status: "canceled")
      space_booking(invoice_status: "requested", group: "Espace annulé", status: "cancelled")
      stay(invoice_status: "requested", status: "canceled", first_name: "Annulée")

      get invoicing_path
      expect(queued).to be_empty
    end

    it "garde dans la file un séjour vivant et sa demande de facture" do
      stay(invoice_status: "requested", status: "confirmed", first_name: "Vivante")
      get invoicing_path
      expect(queued).to eq(["Vivante Séjour"])
      expect(props[:upcoming].first).to include("kind" => "Séjour", "amountCents" => 45_000)
      expect(props[:upcoming].first["invoiceUrl"]).to include(new_finance_sales_invoice_path, "kind=stay")
    end
  end

  # Historique complet des envois, par année (Michael 2026-09-06) : la
  # facturation existe depuis 2023 sur les réservables importés, l'ancienne
  # « mémoire courte » de 15 lignes la rendait invisible.
  # Séjours passés et à venir séparés (Michael 2026-10-19) : les factures en
  # retard d'abord, celles qu'on peut préparer ensuite. Un séjour en cours
  # n'est pas encore en retard, il reste dans « à venir ».
  describe "séjours passés et à venir" do
    it "range chaque facture dans son bloc, les passés en premier" do
      booking(invoice_status: "requested", group: "Chorale passée", from_date: Date.today - 10)
      booking(invoice_status: "requested", group: "Scouts en cours", from_date: Date.today - 1)
      space_booking(invoice_status: "requested", group: "Fanfare à venir", from_date: Date.today + 7)

      get invoicing_path
      expect(labels(:past)).to eq(["Chorale passée"])
      expect(labels(:upcoming)).to eq(["Scouts en cours", "Fanfare à venir"])
    end
  end

  describe "factures envoyées" do
    it "liste les factures déjà envoyées, à part de la file" do
      space_booking(invoice_status: "sent", group: "Déjà facturé")
      get invoicing_path
      expect(labels(:sent)).to eq(["Déjà facturé"])
      expect(queued).to be_empty
    end

    it "montre TOUTE l'année, sans se limiter aux 15 dernières" do
      16.times { |i| space_booking(invoice_status: "sent", group: "Envoi n°#{i + 1} clos") }
      get invoicing_path
      expect(labels(:sent)).to match_array(Array.new(16) { |i| "Envoi n°#{i + 1} clos" })
    end

    it "range l'historique par année, la plus récente d'abord" do
      booking(invoice_status: "sent", group: "Facture de 2024", from_date: Date.new(2024, 5, 10))
      space_booking(invoice_status: "sent", group: "Facture récente")

      get invoicing_path
      expect(labels(:sent)).to eq(["Facture récente"])
      expect(props[:sentYears].last).to eq("label" => "2024", "href" => invoicing_path(year: 2024), "current" => false, "count" => 1)

      get invoicing_path(year: 2024)
      expect(labels(:sent)).to eq(["Facture de 2024"])
    end

    it "retombe sur l'année la plus récente pour une année inconnue" do
      space_booking(invoice_status: "sent", group: "Facture récente")
      get invoicing_path(year: 1999)
      expect(labels(:sent)).to eq(["Facture récente"])
    end

    it "n'affiche pas la section quand rien n'a jamais été envoyé" do
      get invoicing_path
      expect(props[:sentYears]).to be_empty
    end

    # Michael 2026-09-06 : la file affichait « Sébastien Laoureux » là où le
    # client facturé est « Université de Namur » — le réservable historique porte
    # la personne de contact, le séjour porte le client.
    it "libelle un réservable rattaché à un séjour par le client, organisation comprise" do
      customer = Customer.create!(email: "unamur@example.com", customer_type: "organization",
                                  organization_name: "Université de Namur",
                                  first_name: "Sébastien", last_name: "Laoureux")
      s  = Stay.create!(customer: customer, source: "manual", status: "confirmed",
                        arrival_date: Date.today + 3, departure_date: Date.today + 3, total_amount_cents: 14_000)
      sb = SpaceBooking.create!(firstname: "Sébastien", lastname: "Laoureux", group_name: nil,
                                from_date: Date.today + 3, to_date: Date.today + 3,
                                status: "confirmed", invoice_status: "sent", price_cents: 14_000)
      s.stay_items.create!(bookable: sb)

      get invoicing_path
      expect(labels(:sent)).to eq(["Université de Namur"])
    end

    it "garde le nom de groupe du réservable en sous-titre quand il diffère du client" do
      customer = Customer.create!(email: "jean@example.com", first_name: "Jean", last_name: "Dupont")
      s  = Stay.create!(customer: customer, source: "manual", status: "confirmed",
                        arrival_date: Date.today + 3, departure_date: Date.today + 5, total_amount_cents: 15_000)
      b  = booking(invoice_status: "sent", group: "Chorale de Dinant")
      s.stay_items.create!(bookable: b)

      get invoicing_path
      expect(props[:sent].first).to include("label" => "Jean Dupont", "group" => "Chorale de Dinant")
    end
  end

  describe "réservations sans tarif tranché" do
    it "les signale : impossible de facturer sans montant décidé" do
      booking(invoice_status: "", group: "Tarif à trancher", tier: "non défini")
      get invoicing_path
      expect(labels(:unpriced)).to eq(["Tarif à trancher"])
    end

    it "n'affiche pas le bloc quand il n'y a rien à trancher" do
      get invoicing_path
      expect(props[:unpriced]).to be_empty
    end
  end

  describe "PATCH changement de statut" do
    it "marque une facture d'hébergement comme envoyée" do
      b = booking(invoice_status: "requested")
      patch invoicing_status_path(kind: "booking", id: b.id), params: { invoice_status: "sent" }
      expect(response).to redirect_to(invoicing_path)
      expect(b.reload.invoice_status).to eq("sent")
    end

    it "remet une facture d'espace dans la file" do
      sb = space_booking(invoice_status: "sent")
      patch invoicing_status_path(kind: "space_booking", id: sb.id), params: { invoice_status: "requested" }
      expect(sb.reload.invoice_status).to eq("requested")
    end

    it "reste sur l'année d'envois qu'on regardait" do
      sb = space_booking(invoice_status: "sent", from_date: Date.new(2024, 5, 10))
      get invoicing_path(year: 2024)
      patch props[:sent].first["reopenUrl"]
      expect(response).to redirect_to(invoicing_path(year: 2024))
      expect(sb.reload.invoice_status).to eq("requested")
    end

    # Le `kind` pilote un `constantize` : il ne doit accepter QUE les deux clés
    # connues, jamais une classe arbitraire venue des params.
    it "refuse un type de réservation inconnu" do
      patch invoicing_status_path(kind: "User", id: 1), params: { invoice_status: "sent" }
      expect(response).to redirect_to(invoicing_path)
      expect(flash[:alert]).to include("Type de réservation inconnu")
    end

    it "refuse un statut de facture hors liste" do
      b = booking(invoice_status: "requested")
      patch invoicing_status_path(kind: "booking", id: b.id), params: { invoice_status: "n_importe_quoi" }
      expect(flash[:alert]).to include("invalide")
      expect(b.reload.invoice_status).to eq("requested")
    end
  end

  describe "anciennes vues retirées" do
    it "ne route plus /comptabilite" do
      expect { get "/comptabilite" }.to raise_error(ActionController::RoutingError)
    end

    # `/bookings/search` n'explose PAS en RoutingError : depuis le retrait de la
    # route de collection, l'URL retombe sur `bookings#show` avec id="search",
    # donc un RecordNotFound. L'important est qu'elle ne rende plus la recherche.
    it "ne rend plus la recherche de réservations" do
      expect { get "/bookings/search" }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

end
