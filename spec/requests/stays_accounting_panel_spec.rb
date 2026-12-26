require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")

# Section « Comptabilité » de la modale séjour (Michael, 2026-10-19) : au-dessus
# des paiements, le statut de facturation et la note comptable, modifiables sans
# ouvrir le formulaire d'édition.
RSpec.describe "Stays — section Comptabilité de la modale", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "admin-compta-modale@les4sources.be", password: "password123") }
  before { sign_in user }

  let(:customer) do
    Customer.create!(email: "compta-modale@example.com", first_name: "Fanny", last_name: "Facture")
  end

  def create_stay(invoice_status: nil)
    Stay.create!(customer: customer, source: "manual", status: "confirmed", invoice_status: invoice_status,
                 arrival_date: Date.today + 3, departure_date: Date.today + 5)
  end

  describe "la modale" do
    it "montre la section Comptabilité, avec le statut courant" do
      stay = create_stay(invoice_status: "requested")

      expect(sheet_of(stay)["billing"]["status"]).to include("value" => "requested", "url" => update_invoice_status_stay_path(stay))
    end

    it "sélectionne « Non requise » quand aucune facture n'est attendue" do
      status = sheet_of(create_stay)["billing"]["status"]

      expect(status["value"]).to eq("none")
      expect(status["options"].first).to eq("value" => "none", "label" => "Non requise")
    end

    # Michael 2026-11-03 — le virement signalé par le client, partiel compris.
    it "montre le virement signalé par le client et ce qu'il manque" do
      stay = create_stay
      stay.update!(total_amount_cents: 48_500, transfer_notified_at: Time.current, transfer_notified_cents: 15_000)

      expect(sheet_of(stay)["billing"]["transfer"]).to include("150,00", "partiel, il manque 335,00")
    end

    it "ne montre rien sans virement signalé" do
      expect(sheet_of(create_stay)["billing"]["transfer"]).to be_nil
    end
  end

  describe "PATCH /stays/:id/update_invoice_status" do
    it "pose « À fournir » et renvoie la fiche à jour" do
      stay = create_stay

      patch update_invoice_status_stay_path(stay), params: { stay: { invoice_status: "requested" } }, as: :json

      expect(stay.reload.invoice_status).to eq("requested")
      expect(sheet["billing"]["status"]["value"]).to eq("requested")
      expect(sheet["tags"].map { |tag| tag["label"] }).to include("Facture à fournir")
    end

    it "remet à « Non requise » (nil) depuis la valeur none" do
      stay = create_stay(invoice_status: "sent")

      patch update_invoice_status_stay_path(stay), params: { stay: { invoice_status: "none" } }, as: :turbo_stream

      expect(stay.reload.invoice_status).to be_nil
    end

    it "ignore une valeur inconnue" do
      stay = create_stay(invoice_status: "requested")

      patch update_invoice_status_stay_path(stay), params: { stay: { invoice_status: "paid" } }, as: :turbo_stream

      expect(stay.reload.invoice_status).to eq("requested")
    end

    it "redirige vers la fiche sans Turbo" do
      stay = create_stay

      patch update_invoice_status_stay_path(stay), params: { stay: { invoice_status: "sent" } }

      expect(response).to redirect_to(stay_path(stay))
      expect(stay.reload.invoice_status).to eq("sent")
    end
  end

  describe "note comptable" do
    it "invite à en ajouter une, dans la section Comptabilité" do
      stay = create_stay

      expect(sheet_of(stay)["billing"]["note"]).to eq("html" => nil, "url" => update_accounting_notes_stay_path(stay), "edited" => nil)
    end

    it "enregistre la note sans toucher à la note interne" do
      stay = create_stay
      stay.update!(internal_notes: "<p>Clés dans le boîtier.</p>")

      patch update_accounting_notes_stay_path(stay), params: { stay: { accounting_notes: "<p>ASBL Chorale, BE0123.456.789</p>" } }

      expect(response).to redirect_to(stay_path(stay))
      stay.reload
      expect(stay.accounting_note_text).to eq("ASBL Chorale, BE0123.456.789")
      expect(stay.internal_note_text).to eq("Clés dans le boîtier.")
    end

    it "l'affiche dans la modale avec son auteur" do
      stay = create_stay
      PaperTrail.request(whodunnit: user.id.to_s) { stay.update!(accounting_notes: "<p>Facturée le 19/10</p>") }

      note = sheet_of(stay)["billing"]["note"]
      expect(note["html"]).to include("Facturée le 19/10")
      expect(note["edited"]).to include(user.email)
    end

    it "efface la note quand l'éditeur renvoie du HTML creux" do
      stay = create_stay
      stay.update!(accounting_notes: "<p>À effacer</p>")

      patch update_accounting_notes_stay_path(stay), params: { stay: { accounting_notes: "<div><br></div>" } }

      expect(stay.reload.accounting_note?).to be(false)
      expect(ActionText::RichText.where(record: stay, name: "accounting_notes")).to be_empty
    end
  end
end
