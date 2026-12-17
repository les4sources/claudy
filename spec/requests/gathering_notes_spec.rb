require "rails_helper"

# Les notes d'un rassemblement s'écrivent sur sa page même (notes
# collaboratives, Michael 2026-11-29) ; la note mise en forme s'ouvre aussi
# dans la modale Turbo.
RSpec.describe "Notes d'un rassemblement", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "notes@les4sources.be", password: "password123") }
  let(:categorie) { GatheringCategory.create!(name: "Collectif", color: "emerald") }
  let(:gathering) do
    Gathering.create!(gathering_category: categorie, name: "Réunion",
                      starts_at: Time.zone.parse("2026-10-05 14:00"),
                      ends_at: Time.zone.parse("2026-10-05 16:00"),
                      notes: "<h1>Tour de météo</h1><p><strong>Important</strong></p><p>Fin de la note</p>")
  end

  before { sign_in user }

  it "ouvre l'espace de notes sur la page du rassemblement" do
    get gathering_path(gathering)

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("gatherings/show")
    expect(inertia.props[:options]["notes"]).to be(true)
    expect(inertia.props[:urls]["updateNotes"]).to eq(update_notes_gathering_path(gathering))
    expect(inertia.props[:notesHtml]).to include("Tour de météo")
  end

  it "enregistre les notes depuis la page" do
    patch update_notes_gathering_path(gathering), params: { gathering: { notes: "<p>Penser aux gants</p>" } }

    expect(response).to redirect_to(gathering_path(gathering))
    expect(gathering.reload.notes.to_plain_text).to eq("Penser aux gants")
  end

  it "rend la note complète, mise en forme, dans la modale" do
    get notes_gathering_path(gathering), headers: { "Turbo-Frame" => "modal" }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('<turbo-frame id="modal">')
    expect(response.body).to include("<strong>Important</strong>")
    expect(response.body).to include("Fin de la note")
  end
end
