require "rails_helper"

# Le Guide des 4 Sources (Michael, 2026-10-19) : lu par tous les rôles, écrit
# par les Sourciers, chaque page avec son historique.
RSpec.describe "Le Guide des 4 Sources", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:sourcier) { User.create!(email: "michael@les4sources.be", password: "password123", access_roles: %w[sourcier]) }
  let(:kid) { User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid]) }
  let!(:chapitre) { GuideChapter.create!(title: "Procédures", description: "Les gestes du quotidien") }
  let!(:page) do
    GuidePage.new.tap do |p|
      Guide::SavePage.new(p, user: sourcier).call(guide_chapter_id: chapitre.id, title: "Soumettre une note de frais",
                                                  body: "## Le ticket\n\nDéposer le ticket dans le bac **Admin**.")
    end
  end

  context "en lecture (Kid)" do
    before { sign_in kid }

    it "lit le sommaire et la page, sans les gestes d'écriture" do
      get guide_root_path
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("guide/pages/index")
      expect(inertia.props[:sections].sole).to include("title" => "Procédures", "chapters" => ["Soumettre une note de frais"],
                                                       "count" => 1, "readers" => nil)
      expect(inertia.props[:canWrite]).to be(false)

      get guide_page_path(page)
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("guide/pages/show")
      expect(inertia.props[:chapter]["html"]).to include("<strong>Admin</strong>")
      expect(inertia.props[:chapter]["signature"]["by"]).to include("name" => "michael@les4sources.be")
      expect(inertia.props[:canWrite]).to be(false)
    end

    it "cherche dans le Guide" do
      get guide_root_path(q: "ticket admin")
      expect(inertia.props[:results].sole).to include("title" => "Soumettre une note de frais", "section" => "Procédures",
                                                      "url" => guide_page_path(page))
    end

    it "lit l'historique, mais ne modifie rien" do
      get guide_page_revisions_path(page)
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("guide/revisions/index")
      expect(inertia.props[:canWrite]).to be(false)
      expect(inertia.props[:revisions].sole).to include("number" => 1, "current" => true)

      get guide_page_revision_path(page, page.revisions.first)
      expect_inertia.to render_component("guide/revisions/show")
      expect(inertia.props[:revision]).to include("title" => "Soumettre une note de frais", "html" => include("<strong>Admin</strong>"))

      get edit_guide_page_path(page)
      expect(response).to redirect_to(guide_root_path)

      patch guide_page_path(page), params: { guide_page: { body: "Piraté" } }
      expect(page.reload.body).not_to eq("Piraté")
      post guide_chapters_path, params: { guide_chapter: { title: "Nouveau" } }
      expect(GuideChapter.count).to eq(1)
    end
  end

  it "est ouvert à tous les rôles de la maison quand le chapitre les coche tous" do
    chapitre.update!(access_roles: GuideChapter::READER_ROLES)
    Access::TEAM_ROLES.each do |role|
      sign_in User.create!(email: "#{role}@les4sources.be", password: "password123", access_roles: [role])
      get guide_page_path(page)
      expect(response).to have_http_status(:ok), "rôle #{role} : #{response.status}"
    end
  end

  context "en écriture (Sourcier)" do
    before { sign_in sourcier }

    it "crée un chapitre puis une page, la modifie et garde l'historique" do
      post guide_chapters_path, params: { guide_chapter: { title: "Arriver aux 4 Sources" } }
      arriver = GuideChapter.find_by!(title: "Arriver aux 4 Sources")

      get new_guide_page_path(chapter_id: arriver.id)
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("guide/pages/new")
      expect(inertia.props[:chapter]).to eq("title" => "", "guideChapterId" => arriver.id.to_s, "body" => "")
      expect(inertia.props[:linkable]).to include("title" => "Soumettre une note de frais", "section" => "Procédures")

      post guide_pages_path, params: { guide_page: { guide_chapter_id: arriver.id, title: "Les clés", body: "Au bureau." } }
      cles = GuidePage.find_by!(title: "Les clés")
      expect(response).to redirect_to(guide_page_path(cles))

      patch guide_page_path(cles), params: { guide_page: { body: "Au bureau, tiroir du haut.", summary: "Précision" } }
      expect(cles.reload.body).to eq("Au bureau, tiroir du haut.")
      expect(cles.revisions.map(&:summary)).to eq(["Précision", nil])

      get guide_page_revisions_path(cles)
      expect(inertia.props[:canWrite]).to be(true)
      expect(inertia.props[:revisions].map { |version| version.slice("number", "summary", "current") })
        .to eq([{ "number" => 2, "summary" => "Précision", "current" => true },
                { "number" => 1, "summary" => nil, "current" => false }])

      post restore_guide_page_revision_path(cles, cles.revisions.last)
      expect(cles.reload.body).to eq("Au bureau.")
      expect(cles.revisions.count).to eq(3)
    end

    it "refuse une page sans titre" do
      post guide_pages_path, params: { guide_page: { guide_chapter_id: chapitre.id, title: "" } }
      follow_redirect!
      expect_inertia.to render_component("guide/pages/new")
      expect(inertia.props[:errors]).to have_key(:title)
      expect(GuidePage.count).to eq(1)
    end

    it "refuse une section sans titre" do
      patch guide_chapter_path(chapitre), params: { guide_chapter: { title: "" } }
      follow_redirect!
      expect_inertia.to render_component("guide/chapters/edit")
      expect(inertia.props[:errors]).to have_key(:title)
      expect(chapitre.reload.title).to eq("Procédures")
    end

    it "range chapitres et pages au glisser-déposer" do
      autre = GuideChapter.create!(title: "Partir")
      patch reorder_guide_chapters_path, params: { ids: [autre.id, chapitre.id] }, as: :json
      expect(GuideChapter.ordered.to_a).to eq([autre, chapitre])

      patch reorder_pages_guide_chapter_path(autre), params: { ids: [page.id] }, as: :json
      expect(page.reload.chapter).to eq(autre)
    end

    it "ne supprime un chapitre qu'une fois vide, et retire une page sans perdre son historique" do
      delete guide_chapter_path(chapitre)
      expect(GuideChapter.exists?(chapitre.id)).to be(true)

      delete guide_page_path(page)
      expect(GuidePage.exists?(page.id)).to be(false)
      expect(GuidePageRevision.where(guide_page_id: page.id)).to exist

      delete guide_chapter_path(chapitre)
      expect(GuideChapter.exists?(chapitre.id)).to be(false)
    end
  end

  # Michael, 2026-11-12 : l'accueil montre les sections, une section ses
  # chapitres à lire d'affilée avec le menu à droite.
  describe "une section" do
    let!(:deuxieme) do
      GuidePage.new.tap do |p|
        Guide::SavePage.new(p, user: sourcier).call(guide_chapter_id: chapitre.id, title: "Payer une facture",
                                                    body: "Virement depuis **Triodos**.")
      end
    end

    it "montre tous ses chapitres et le menu" do
      sign_in kid

      get guide_chapter_path(chapitre)
      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("guide/chapters/show")
      expect(inertia.props[:section]).to include("title" => "Procédures", "description" => "Les gestes du quotidien",
                                                 "readers" => nil)
      chapitres = inertia.props[:chapters]
      expect(chapitres.map { |c| c["id"] }).to eq([page.id, deuxieme.id])
      expect(chapitres.first["html"]).to include("<strong>Admin</strong>")
      expect(chapitres.last["html"]).to include("<strong>Triodos</strong>")
      expect(inertia.props[:canWrite]).to be(false)
      expect(inertia.props[:tables]).to eq([])

      get guide_page_path(deuxieme)
      expect(inertia.props[:menu]["chapters"].map { |c| c["url"] }).to eq([guide_page_path(page), guide_page_path(deuxieme)])
      expect(inertia.props[:previous]).to include("title" => "Soumettre une note de frais", "url" => guide_page_path(page))
      expect(inertia.props[:following]).to be_nil
    end

    it "donne aux rédacteurs de quoi modifier et ranger la section" do
      sign_in sourcier

      get guide_chapter_path(chapitre)
      expect(inertia.props[:canWrite]).to be(true)
      expect(inertia.props[:urls]).to include("editSection" => edit_guide_chapter_path(chapitre),
                                              "newPage" => new_guide_page_path(chapter_id: chapitre.id),
                                              "reorderPages" => reorder_pages_guide_chapter_path(chapitre),
                                              "createTable" => guide_chapter_tables_path(chapitre))
      expect(inertia.props[:section]["readers"]).to start_with("Lue par les Sourciers et")

      patch guide_chapter_path(chapitre), params: { guide_chapter: { title: "Procédures du quotidien" } }
      expect(response).to redirect_to(guide_chapter_path(chapitre.reload))
    end

    it "garde une section fermée au rôle" do
      chapitre.update!(access_roles: [])
      sign_in kid
      get guide_chapter_path(chapitre)
      expect(response).to redirect_to(guide_root_path)
    end
  end

  # Les liens « Voir la procédure » posés jusqu'au 2026-12-22 ne s'ajoutent
  # plus ; le chapitre qu'ils visent les liste encore.
  it "liste au pied d'un chapitre les écrans qui y renvoient" do
    GuideScreenLink.create!(screen: "events#index", page: page, path: "/events", label: "Activités")
    sign_in kid
    get guide_page_path(page)
    expect(inertia.props[:screens]).to eq([{ "name" => "Activités", "url" => "/events" }])
  end

  describe "liens [[Titre]]" do
    before { sign_in sourcier }

    it "montre les pages qui renvoient ici, et ouvre la création d'une page manquante" do
      accueil = GuidePage.new.tap do |p|
        Guide::SavePage.new(p, user: sourcier).call(guide_chapter_id: chapitre.id, title: "Accueil",
                                                    body: "Voir [[Soumettre une note de frais]] et [[Clés du gîte]].")
      end

      get guide_page_path(page)
      expect(inertia.props[:backlinks].sole).to include("title" => "Accueil", "url" => guide_page_path(accueil))

      get guide_page_path(accueil)
      expect(inertia.props[:chapter]["html"]).to include(%(class="guide-wikilink">Soumettre une note de frais</a>),
                                                         new_guide_page_path(title: "Clés du gîte"))

      get new_guide_page_path(title: "Clés du gîte")
      expect(inertia.props[:chapter]).to include("title" => "Clés du gîte")
    end
  end
end
