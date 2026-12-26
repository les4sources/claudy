require "rails_helper"

# Catalogue du design system (/design-system, Michael 2026-12-21) : une page
# par bloc, les paramètres de l'adresse renvoyés aux démos de filtres, et les
# deux envois d'essai (formulaire, geste) qui répondent comme un vrai écran —
# erreurs de Rails sous la clé de chaque champ, message flash passé à la page
# et pas rendu une seconde fois par la mise en page Slim. Rien n'est enregistré.
RSpec.describe "Design System", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "ds@les4sources.be", password: "password123") }
  let(:inertia_headers) { { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s } }

  before { sign_in user }

  it "rend la vue d'ensemble" do
    get design_system_path

    expect_inertia.to render_component("design_system/show")
    expect(inertia.props[:slug]).to be_nil
    expect(inertia.props[:urls]["essai"]).to eq(design_system_try_path)
  end

  it "rend la page d'un bloc avec les paramètres de l'adresse, bornés" do
    get design_system_page_path("filtres", q: "scouts", statut: "ok", types: %w[gite camping], page: 500, sens: "n'importe")

    expect_inertia.to render_component("design_system/show")
    expect(inertia.props[:slug]).to eq("filtres")
    expect(inertia.props[:query]).to eq("q" => "scouts", "statut" => "ok", "types" => %w[gite camping], "page" => 99, "tri" => "", "sens" => "asc", "mois" => "", "jour" => "")
  end

  it "garde le mois et le jour du calendrier, pas une date qui n'existe pas" do
    get design_system_page_path("calendrier", mois: "2027-02", jour: "2027-02-13")
    expect(inertia.props[:query]).to include("mois" => "2027-02", "jour" => "2027-02-13")

    get design_system_page_path("calendrier", mois: "2027-13", jour: "2027-02-31")
    expect(inertia.props[:query]).to include("mois" => "", "jour" => "")
  end

  it "refuse un nom de bloc mal formé (404 en production)" do
    expect { get "/design-system/Pas%20un%20bloc" }.to raise_error(ActionController::RoutingError)
  end

  it "envoie l'ancienne vitrine du socle vers le catalogue" do
    get "/exemple-react/socle"

    expect(response).to redirect_to("/design-system")
  end

  it "renvoie les erreurs de Rails sous la clé de chaque champ, en camelCase comme les props" do
    post design_system_try_path, params: { essai: { label: "", amount_cents: 0 } }, headers: inertia_headers

    expect(response).to redirect_to(design_system_page_path("formulaire"))
    follow_redirect!(headers: inertia_headers)
    expect(response.parsed_body["props"]["errors"]).to eq(
      "essai.label" => "Donne un libellé.",
      "essai.amountCents" => "Le montant doit être plus grand que zéro.",
      "essai.account" => "Choisis un compte.",
      "essai.date" => "Choisis une date."
    )
  end

  it "ne prend pas un montant absent pour zéro" do
    post design_system_try_path, params: { essai: { label: "Buffet", amount_cents: nil } }, headers: inertia_headers

    follow_redirect!(headers: inertia_headers)
    expect(response.parsed_body["props"]["errors"]).to include("essai.amountCents" => "Donne un montant.")
  end

  it "passe le message flash à la page, sans le rendre une seconde fois en Slim" do
    post design_system_try_path, params: { essai: { label: "Buffet", amount_cents: 1250, account: "601100", date: "2027-01-08" } }

    follow_redirect!

    expect_inertia.to have_flash(notice: "Essai réussi : « Buffet », 12,50 €. Rien n’a été enregistré.")
    expect(Nokogiri::HTML(response.body).at_css("#messages")).to be_nil
  end

  it "répond à un geste par un message, et revient sur la page du bloc" do
    post design_system_gesture_path, params: { back: "gestes", kind: "alert", label: "Mois arrêté" }

    expect(response).to redirect_to(design_system_page_path("gestes"))
    expect(flash[:alert]).to start_with("Refusé : « Mois arrêté ».")
  end

  it "ne suit pas un retour qui n'est pas un bloc" do
    post design_system_gesture_path, params: { back: "https://ailleurs.example", kind: "autre" }

    expect(response).to redirect_to(design_system_path)
    expect(flash[:notice]).to start_with("C’est fait : « Geste ».")
  end

  it "n'enlève pas les messages des écrans Slim" do
    get sourciers_agenda_path

    expect(Nokogiri::HTML(response.body).at_css("#messages")).to be_present
  end
end
