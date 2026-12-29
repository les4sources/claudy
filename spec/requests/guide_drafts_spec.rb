require "rails_helper"

# Les sections du Guide en brouillon (Michael, 2026-12-29) : elles gardent tout,
# sortent du Guide publié, et ne s'ouvrent plus qu'à celles et ceux qui l'écrivent.
RSpec.describe "Sections du Guide en brouillon", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:sourcier) { User.create!(email: "michael@les4sources.be", password: "password123", access_roles: %w[sourcier]) }
  let(:kid) { User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid]) }

  let!(:procedures) { GuideChapter.create!(title: "Procédures") }
  let!(:activites) { GuideChapter.create!(title: "Porter une activité") }
  let!(:tableau) { activites.tables.create!(title: "Porteurs", columns: [{ "id" => "nom", "name" => "Nom", "type" => "text" }]) }

  def page_dans(chapitre, titre, body)
    GuidePage.new.tap { |page| Guide::SavePage.new(page, user: sourcier).call(guide_chapter_id: chapitre.id, title: titre, body: body) }
  end

  let!(:note) { page_dans(procedures, "Rentrer une note de frais", "Voir aussi [[Ouvrir ses créneaux]].") }
  let!(:creneaux) { page_dans(activites, "Ouvrir ses créneaux", "Dans le calendrier.") }
  let!(:tarifs) { page_dans(activites, "Fixer ses tarifs", "Au plus juste.") }

  it "dépublie une section sans rien perdre, puis la republie" do
    sign_in sourcier
    get guide_root_path
    expect(inertia.props[:drafts]).to eq(0)

    patch unpublish_guide_chapter_path(activites)
    expect(response).to redirect_to(drafts_guide_chapters_path)

    get drafts_guide_chapters_path
    expect_inertia.to render_component("guide/chapters/drafts")
    expect(inertia.props[:sections].sole).to include("title" => "Porter une activité", "count" => 2,
                                                     "publishUrl" => publish_guide_chapter_path(activites))

    get guide_root_path
    expect(inertia.props[:sections].pluck("title")).to eq(["Procédures"])
    expect(inertia.props[:recent].pluck("title")).to eq(["Rentrer une note de frais"])
    expect(inertia.props[:drafts]).to eq(1)

    patch publish_guide_chapter_path(activites)
    expect(response).to redirect_to(guide_chapter_path(activites))
    get guide_root_path
    expect(inertia.props[:sections].pluck("title")).to eq(["Procédures", "Porter une activité"])
  end

  context "quand une section est en brouillon" do
    before { activites.update!(draft: true) }

    it "l'ouvre et la modifie comme avant, pour un Sourcier" do
      sign_in sourcier

      get guide_chapter_path(activites)
      expect(inertia.props[:section]).to include("draft" => true, "readers" => start_with("Une fois publiée, lue par"))
      expect(inertia.props[:chapters].size).to eq(2)
      expect(inertia.props[:tables].size).to eq(1)

      # Elle se feuillette seule, sans passer d'elle au Guide publié.
      get guide_page_path(creneaux)
      expect(inertia.props[:chapter]["section"]).to include("draft" => true)
      expect(inertia.props[:menu]["chapters"].pluck("title")).to eq(["Ouvrir ses créneaux", "Fixer ses tarifs"])
      expect(inertia.props[:menu]["otherSections"].pluck("title")).to eq(["Procédures"])
      expect(inertia.props[:previous]).to be_nil
      expect(inertia.props[:following]).to include("title" => "Fixer ses tarifs")

      patch guide_page_path(creneaux), params: { guide_page: { body: "Dans l'agenda." } }
      expect(creneaux.reload.body).to eq("Dans l'agenda.")

      post guide_pages_path, params: { guide_page: { guide_chapter_id: activites.id, title: "Matériel" } }
      expect(flash[:notice]).to include("en brouillon")
    end

    it "la sort des menus, de la recherche et de la palette, même pour un Sourcier" do
      sign_in sourcier

      get guide_root_path(q: "calendrier")
      expect(inertia.props[:results]).to eq([])
      expect(CommandPalette::Search.new(user: sourcier, query: "calendrier").guide_pages).to eq([])

      get guide_page_path(note)
      expect(inertia.props[:menu]["otherSections"]).to eq([])
      expect(inertia.props[:following]).to be_nil
      # Le lien vers un brouillon reste un lien : sinon on recréerait le chapitre.
      expect(inertia.props[:chapter]["html"]).to include(guide_page_path(creneaux))
    end

    it "la ferme à qui ne fait que lire" do
      sign_in kid

      get guide_root_path
      expect(inertia.props[:sections].pluck("title")).to eq(["Procédures"])
      expect(inertia.props[:drafts]).to eq(0)

      [guide_chapter_path(activites), guide_page_path(creneaux), guide_page_revisions_path(creneaux), drafts_guide_chapters_path].each do |path|
        get path
        expect(response).to redirect_to(guide_root_path), path
      end
      get export_guide_table_path(tableau)
      expect(response).to have_http_status(:not_found)

      get guide_page_path(note)
      expect(inertia.props[:chapter]["html"]).not_to include(guide_page_path(creneaux))

      patch publish_guide_chapter_path(activites)
      expect(activites.reload).to be_draft
      patch unpublish_guide_chapter_path(procedures)
      expect(procedures.reload).not_to be_draft
    end
  end
end
