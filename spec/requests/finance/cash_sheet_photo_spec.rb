require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# La photo de la feuille papier de caisse (Michael, 2026-11-12) : une par mois,
# pour référence, remplaçable.
RSpec.describe "Comptabilité > Caisse — la photo de la feuille papier", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "caisse-photo@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let(:caisse_compte) { build_general_account(code: "570000", name: "Caisse") }
  let!(:caisse) { build_cash_account(entity, caisse_compte, name: "Caisse du domaine", kind: "cash") }

  let(:photo) { fixture_file_upload("fiche.png", "image/png") }
  let(:pdf) { fixture_file_upload("ticket.pdf", "application/pdf") }

  before { sign_in user }

  def upload(file, month: "2026-06")
    post finance_cash_sheet_photo_path(month: month, cash_account_id: caisse.id), params: { photo: file }
  end

  def sheet_photo_props(month)
    get finance_cash_sheet_path(month: month)
    inertia.props[:sheet]["photo"]
  end

  it "dit où envoyer la photo du mois tant qu'il n'y en a pas" do
    expect(sheet_photo_props("2026-06")).to be_nil
    expect(inertia.props[:sheet]["urls"]["photo"]).to eq(finance_cash_sheet_photo_path(month: "2026-06", cash_account_id: caisse.id))
  end

  it "joint la photo au mois et l'affiche sur la feuille" do
    expect { upload(photo) }.to change(CashSheetPhoto, :count).by(1)

    sheet_photo = CashSheetPhoto.for(caisse, Date.new(2026, 6, 1))
    expect(sheet_photo.file.filename.to_s).to eq("fiche.png")
    expect(sheet_photo.uploaded_by).to eq(user)

    expect(sheet_photo_props("2026-06")).to include("filename" => "fiche.png", "image" => true, "by" => user.display_name)
    # Le mois voisin n'a pas de photo.
    expect(sheet_photo_props("2026-07")).to be_nil
  end

  it "remplace la photo du mois au lieu d'en ajouter une seconde" do
    upload(photo)

    expect { upload(pdf) }.not_to change(CashSheetPhoto, :count)
    expect(CashSheetPhoto.for(caisse, Date.new(2026, 6, 1)).file.filename.to_s).to eq("ticket.pdf")
  end

  it "se joint aussi à un mois arrêté : elle ne passe aucune écriture" do
    allow(MonthClosing).to receive(:closed?).and_return(true)

    expect { upload(photo) }.to change(CashSheetPhoto, :count).by(1)
  end

  it "refuse un fichier qui n'est ni une photo ni un PDF" do
    texte = fixture_file_upload("unifi_devices.json", "application/json")

    expect { upload(texte) }.not_to change(CashSheetPhoto, :count)
    expect(flash[:alert]).to include("photo (JPEG, PNG, HEIC…) ou un PDF")
  end

  it "retire la photo du mois" do
    upload(photo)

    expect do
      delete finance_cash_sheet_photo_path(month: "2026-06", cash_account_id: caisse.id)
    end.to change(CashSheetPhoto, :count).by(-1)
  end

  it "revient à la feuille du même mois" do
    upload(photo)

    expect(response).to redirect_to(finance_cash_sheet_path(month: "2026-06", cash_account_id: caisse.id))
  end
end
