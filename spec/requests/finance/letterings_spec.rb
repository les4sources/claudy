require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Livres › Lettrage (Michael, 2026-12-22).
RSpec.describe "Comptabilité > Lettrage", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "lettrage@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2026) }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:honoraires) { build_general_account(code: "613000", name: "Honoraires", klass: 6, nature: "expense") }
  let!(:gaelle) { ThirdParty.create!(code: "DEFAYS", name: "Gaëlle de Fays", kind: "supplier") }

  def ligne(cents, tiers, journal:, on:)
    counter = journal == "purchases" ? honoraires : banque
    lines = [{ account: fournisseurs, third_party: tiers }, { account: counter }]
    lines[0][cents.positive? ? :debit_cents : :credit_cents] = cents.abs
    lines[1][cents.positive? ? :credit_cents : :debit_cents] = cents.abs
    Accounting::PostDocument.new(legal_entity: entity, journal: journal, entry_date: on, label: "Pièce #{cents}", lines: lines).run!
                            .journal_lines.find_by(general_account: fournisseurs)
  end

  before do
    travel_to Time.zone.parse("2026-12-22 10:00")
    sign_in user
  end

  let!(:facture) { ligne(-18_000, gaelle, journal: "purchases", on: Date.new(2026, 3, 1)) }
  let!(:paiement) { ligne(18_000, gaelle, journal: "bank", on: Date.new(2026, 4, 1)) }
  let!(:orphelin) { ligne(5_000, nil, journal: "bank", on: Date.new(2026, 5, 1)) }

  it "résume les postes ouverts par tiers" do
    get finance_letterings_path(legal_entity_id: entity.id)

    expect_inertia.to render_component("finance/letterings/index")
    expect(inertia.props[:summaries].map { |s| [s["name"], s["count"]] }).to eq([["(sans tiers)", 1], ["Gaëlle de Fays", 2]])
    expect(inertia.props[:guide]["terms"].map { |t| t["word"] }).to include("Lettrage")
  end

  it "lettre une sélection qui fait zéro, et la délettre" do
    get finance_letterings_path(legal_entity_id: entity.id, third_party_id: gaelle.id)
    expect(inertia.props[:openLines].map { |l| l["signedCents"] }).to eq([-18_000, 18_000])

    post finance_letterings_path, params: { line_ids: [facture.id, paiement.id] }
    expect(flash[:notice]).to include("Lettrage A")
    lettering = Lettering.sole

    get finance_letterings_path(legal_entity_id: entity.id, third_party_id: gaelle.id)
    expect(inertia.props[:openLines]).to be_empty
    expect(inertia.props[:letterings].sole["code"]).to eq("A")

    delete finance_lettering_path(lettering)
    expect(facture.reload.lettering_id).to be_nil
  end

  it "dit pourquoi une sélection ne se lettre pas" do
    post finance_letterings_path, params: { line_ids: [facture.id, orphelin.id] }

    expect(flash[:alert]).to include("attribue d'abord un tiers")
  end

  it "lettre les paires évidentes de tous les tiers" do
    post auto_finance_letterings_path, params: { legal_entity_id: entity.id, side: "suppliers" }

    expect(flash[:notice]).to eq("1 lettrage posé.")
  end

  it "donne un tiers à une ligne qui n'en a pas" do
    get finance_letterings_path(legal_entity_id: entity.id, third_party_id: "none")
    expect(inertia.props[:thirdPartyOptions].map { |o| o["label"] }).to include("Gaëlle de Fays")

    post assign_finance_letterings_path, params: { line_id: orphelin.id, third_party_id: gaelle.id }

    expect(orphelin.reload.third_party).to eq(gaelle)
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])

    get finance_letterings_path

    expect(response).to redirect_to(root_path)
  end
end
