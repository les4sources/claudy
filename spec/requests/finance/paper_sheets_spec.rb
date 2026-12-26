require "rails_helper"

# Issue #158 — écrans Finances > Fiches papier.
RSpec.describe "Finances > Fiches papier", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:household) { Household.create!(name: "Chevêche", kind: "resident") }
  let!(:ada) { MemberAccount.create!(kind: "household", household: household, name: "Ada") }
  let!(:moinette) do
    item = CatalogItem.create!(name: "Moinette", channel: "bar", unit: "piece")
    item.catalog_prices.create!(active_from: Date.new(2023, 1, 1), member_price_cents: 210)
    item
  end
  let(:sheet) { PaperSheet.create!(period_month: Date.new(2026, 8, 1), channel: "bar") }

  before { sign_in user }

  describe "GET /finance/paper_sheets/:id/encode" do
    it "rend une ligne par article du canal et une colonne par compte actif" do
      get encode_finance_paper_sheet_path(sheet)

      expect_inertia.to render_component("finance/paper_sheets/encode")
      expect(inertia.props[:items].sole).to include("id" => moinette.id, "name" => "Moinette", "priceCents" => 210)
      expect(inertia.props[:accounts].sole).to include("id" => ada.id, "name" => "Ada")
    end

    it "n'affiche pas les articles d'un autre canal" do
      CatalogItem.create!(name: "Avoine", channel: "grocery", unit: "kg")

      get encode_finance_paper_sheet_path(sheet)

      expect(response.body).not_to include("Avoine")
    end

    it "rouvre la grille sur ce qui est encodé, et dit ce qui est verrouillé" do
      post save_encoding_finance_paper_sheet_path(sheet), params: {
        entry_mode: "quantity", cells: { ada.id.to_s => { moinette.id.to_s => "1,5" } }
      }
      sheet.account_entries.sole.update!(locked_at: Time.current)

      get encode_finance_paper_sheet_path(sheet)

      expect(inertia.props[:cells]).to eq([{ "accountId" => ada.id, "itemId" => moinette.id, "value" => "1,5", "locked" => true }])
    end

    it "ne propose aucune ligne quand le canal n'a pas d'article" do
      vide = PaperSheet.create!(period_month: Date.new(2026, 8, 1), channel: "meal")

      get encode_finance_paper_sheet_path(vide)

      expect(inertia.props[:items]).to be_empty
    end
  end

  describe "POST save_encoding" do
    it "crée les écritures de la matrice" do
      expect {
        post save_encoding_finance_paper_sheet_path(sheet), params: {
          entry_mode: "quantity", cells: { ada.id.to_s => { moinette.id.to_s => "3" } }
        }
      }.to change(AccountEntry, :count).by(1)

      expect(AccountEntry.last.amount_cents).to eq(630)
      expect(AccountEntry.last.paper_sheet_id).to eq(sheet.id)
    end

    it "réenregistrer ne duplique rien" do
      post save_encoding_finance_paper_sheet_path(sheet), params: {
        entry_mode: "quantity", cells: { ada.id.to_s => { moinette.id.to_s => "3" } }
      }

      expect {
        post save_encoding_finance_paper_sheet_path(sheet), params: {
          entry_mode: "quantity", cells: { ada.id.to_s => { moinette.id.to_s => "4" } }
        }
      }.not_to change(AccountEntry, :count)

      expect(AccountEntry.last.amount_cents).to eq(840)
    end

    it "remonte le récapitulatif dans le message" do
      post save_encoding_finance_paper_sheet_path(sheet), params: {
        entry_mode: "quantity", cells: { ada.id.to_s => { moinette.id.to_s => "3" } }
      }

      follow_redirect!
      expect(response.body).to include("1 créée(s)")
    end
  end

  describe "CRUD" do
    it "liste les fiches avec leur total" do
      post save_encoding_finance_paper_sheet_path(sheet), params: {
        entry_mode: "quantity", cells: { ada.id.to_s => { moinette.id.to_s => "3" } }
      }

      get finance_paper_sheets_path

      expect(inertia.props[:sheets].sole).to include("month" => "Août 2026", "channel" => "Bar", "entriesCount" => 1, "totalCents" => 630)
    end

    it "refuse une fiche sans mois, et le dit" do
      post finance_paper_sheets_path, params: { paper_sheet: { period_month: "", channel: "bar", entry_mode: "quantity" } }

      follow_redirect!
      expect(inertia.props[:errors].to_h.symbolize_keys).to have_key(:periodMonth)
    end

    it "crée une fiche et redirige vers son encodage" do
      post finance_paper_sheets_path, params: {
        paper_sheet: { period_month: "2026-08-15", channel: "bar", entry_mode: "quantity" }
      }

      # N'importe quel jour du mois se cale sur le 1er.
      expect(PaperSheet.last.period_month).to eq(Date.new(2026, 8, 1))
      expect(response).to redirect_to(encode_finance_paper_sheet_path(PaperSheet.last))
    end
  end

  # Issue #211 — le champ photo ne produisait aucun attachement : le form builder
  # rendait un `text_field` déguisé, le formulaire partait sans `enctype` et
  # ActiveStorage ne recevait qu'un nom de fichier, en texte.
  describe "photo de la fiche" do
    let(:photo) { fixture_file_upload("fiche.png", "image/png") }

    it "attache la photo à la création" do
      post finance_paper_sheets_path, params: {
        paper_sheet: { period_month: "2026-08-15", channel: "bar", entry_mode: "quantity", photo: photo }
      }

      fiche = PaperSheet.last
      expect(fiche.photo).to be_attached
      expect(fiche.photo.filename.to_s).to eq("fiche.png")
    end

    it "attache la photo à la modification" do
      patch finance_paper_sheet_path(sheet), params: { paper_sheet: { photo: photo } }

      expect(sheet.reload.photo).to be_attached
    end

    # Enregistrer la fiche sans re-choisir de fichier ne doit pas la vider :
    # le navigateur ne poste alors rien pour ce champ.
    it "conserve la photo quand on ré-enregistre sans en choisir une" do
      sheet.photo.attach(io: Rails.root.join("spec/fixtures/files/fiche.png").open, filename: "fiche.png", content_type: "image/png")

      patch finance_paper_sheet_path(sheet), params: { paper_sheet: { notes: "Relu" } }

      expect(sheet.reload.photo).to be_attached
      expect(sheet.notes).to eq("Relu")
    end

    it "montre la photo sur l'écran d'encodage et sur le formulaire d'édition" do
      sheet.photo.attach(io: Rails.root.join("spec/fixtures/files/fiche.png").open, filename: "fiche.png", content_type: "image/png")

      get encode_finance_paper_sheet_path(sheet)
      photo = { "url" => rails_blob_path(sheet.photo, only_path: true), "filename" => "fiche.png", "image" => true }
      expect(inertia.props[:photo]).to eq(photo)

      get edit_finance_paper_sheet_path(sheet)
      expect(inertia.props[:photo]).to eq(photo)
    end

    it "n'affiche rien de cassé quand la fiche n'a pas de photo" do
      get encode_finance_paper_sheet_path(sheet)

      expect(inertia.props[:photo]).to be_nil
    end
  end

  describe "sans authentification" do
    it "redirige vers la connexion" do
      sign_out user

      get finance_paper_sheets_path

      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
