require "rails_helper"

# Socle commun des écrans React (lot 0, 2026-12-21) : la vitrine
# `/exemple-react/socle` et l'aller-retour d'un formulaire Inertia — erreurs
# de Rails rendues sous les champs, message flash passé à la page (et pas en
# double par la mise en page Slim). docs/ecrans-react.md.
RSpec.describe "Socle des écrans React", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "socle@les4sources.be", password: "password123") }
  let!(:account) { GeneralAccount.create!(code: "601100", name: "Achats buffets") }
  let(:inertia_headers) { { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s } }

  before do
    GeneralAccount.create!(code: "700100", name: "Ventes bar")
    sign_in user
  end

  it "rend la vitrine avec les choix de la liste cherchable" do
    get react_example_components_path

    expect_inertia.to render_component("react_example/components")
    expect(inertia.props[:accounts].map(&:deep_stringify_keys)).to eq([{ "value" => account.id.to_s, "label" => "601100 Achats buffets" }])
    expect(inertia.props[:submitUrl]).to eq(react_example_components_path)
  end

  it "renvoie les erreurs de Rails sous la clé de chaque champ, en camelCase comme les props" do
    post react_example_components_path, params: { essai: { label: "", amount_cents: 0 } }, headers: inertia_headers

    expect(response).to redirect_to(react_example_components_path)
    follow_redirect!(headers: inertia_headers)
    errors = response.parsed_body["props"]["errors"]
    expect(errors).to eq("essai.label" => "Donne un libellé.",
                         "essai.amountCents" => "Le montant doit être plus grand que zéro.",
                         "essai.accountId" => "Choisis un compte.")
  end

  it "passe le message flash à la page, sans le rendre une seconde fois en Slim" do
    post react_example_components_path, params: { essai: { label: "Buffet", amount_cents: 1250, account_id: account.id } }

    follow_redirect!

    expect_inertia.to have_flash(notice: "Essai réussi : « Buffet », 12,50 €. Rien n’a été enregistré.")
    html = Nokogiri::HTML(response.body)
    expect(html.at_css("#messages")).to be_nil
  end

  it "n'enlève pas les messages des écrans Slim" do
    sign_in user
    get root_path

    expect(Nokogiri::HTML(response.body).at_css("#messages")).to be_present
  end
end
