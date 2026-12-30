require "rails_helper"

# La section Documents (Michael, 2026-11-12) : dossiers, envoi de fichiers,
# renommer, déplacer, corbeille, aperçu. Ouverte aux Sourciers et à
# l'Administratif ; les autres rôles ne la voient pas.
RSpec.describe "Documents", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:sourcier) { User.create!(email: "michael@les4sources.be", password: "password123", access_roles: %w[sourcier]) }
  let(:pdf) { fixture_file_upload(Rails.root.join("spec/fixtures/files/ticket.pdf"), "application/pdf") }
  let(:png) { fixture_file_upload(Rails.root.join("spec/fixtures/files/capture.png"), "image/png") }
  let!(:admin) { DocumentFolder.create!(name: "Administratif") }
  let!(:contrats) { DocumentFolder.create!(name: "Contrats", parent: admin) }

  def html = Nokogiri::HTML(response.body)

  def names(list) = inertia.props[list].pluck("name")

  def add_file(name, folder: nil, upload: pdf)
    DocumentFile.new(name: name, folder: folder).tap do |file|
      file.file.attach(upload)
      file.save!
    end
  end

  describe "accès" do
    it "ouvre la section aux Sourciers et à l'Administratif, en écriture" do
      %w[sourcier administratif].each do |role|
        user = User.create!(email: "#{role}@les4sources.be", password: "password123", access_roles: [role])
        sign_in user
        get documents_path
        expect(response).to have_http_status(:ok)
        expect_inertia.to render_component("documents/folders/show")
        expect(inertia.props[:canWrite]).to be(true)
        sign_out user
      end
    end

    it "ferme la section aux autres rôles, et la retire de la navigation" do
      kid = User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid communication])
      sign_in kid
      get documents_path
      expect(response).to redirect_to(root_path)

      post documents_folders_path, params: { folder: { name: "Pirate" } }
      expect(DocumentFolder.where(name: "Pirate")).to be_empty

      get download_documents_file_path(add_file("Statuts.pdf"))
      expect(response).not_to have_http_status(:ok)

      get root_path
      expect(response.body).not_to include(documents_path)
    end

    it "met Documents dans la barre latérale" do
      sign_in sourcier
      get documents_path
      expect(sidebar).to include(hash_including("label" => "Documents", "url" => documents_path))
    end
  end

  context "en Sourcier" do
    before { sign_in sourcier }

    it "montre la racine : l'arbre, les dossiers et les fichiers" do
      add_file("Charte du collectif.pdf")
      get documents_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:folder]).to be_nil
      expect(inertia.props[:summary]).to match(/\A1 dossier et 1 fichier \(.+\)\.\z/)
      expect(inertia.props[:tree]["nodes"].pluck("name")).to eq(["Administratif"])
      expect(inertia.props[:tree]["rootCount"]).to eq(1)
      expect(names(:folders)).to eq(["Administratif"])
      expect(names(:files)).to eq(["Charte du collectif.pdf"])
      expect(inertia.props[:files].first["icon"]).to include("kind" => "pdf", "badge" => "PDF")
    end

    it "ouvre un dossier, avec son fil d'Ariane et l'arbre ouvert jusqu'à lui" do
      get documents_folder_path(contrats)

      expect(inertia.props[:folder]["name"]).to eq("Contrats")
      expect(inertia.props[:path].pluck("name")).to eq(%w[Administratif Contrats])
      expect(inertia.props[:tree]["nodes"].first["children"].pluck("name")).to eq(["Contrats"])
      expect(inertia.props[:summary]).to eq("Ce dossier est vide.")
    end

    it "crée un dossier, et numérote un nom déjà pris" do
      post documents_folders_path, params: { folder: { name: "Assurances", parent_id: admin.id } }
      expect(response).to redirect_to(documents_folder_path(admin))
      expect(admin.children.kept.pluck(:name)).to include("Assurances")

      post documents_folders_path, params: { folder: { name: "contrats", parent_id: admin.id } }
      expect(admin.children.kept.pluck(:name)).to include("contrats (2)")
    end

    describe "envoyer des fichiers" do
      it "range plusieurs fichiers dans le dossier, et numérote un doublon de nom" do
        add_file("ticket.pdf", folder: contrats)
        post documents_files_path, params: { folder_id: contrats.id, files: [pdf, png] }

        expect(response).to have_http_status(:see_other)
        expect(contrats.files.kept.pluck(:name)).to contain_exactly("ticket.pdf", "ticket (2).pdf", "capture.png")
        expect(contrats.files.kept.last.uploaded_by).to eq(sourcier)
        expect(flash[:notice]).to eq("2 fichiers envoyés dans « Contrats ».")
      end

      it "ouvre le dossier d'arrivée et y montre les nouveaux venus" do
        add_file("Déjà là.pdf", folder: contrats)
        post documents_files_path, params: { folder_id: contrats.id, files: [pdf] }
        follow_redirect!

        expect(inertia.props[:folder]["name"]).to eq("Contrats")
        expect(inertia.props[:files].to_h { |file| file.values_at("name", "fresh") }).to eq("Déjà là.pdf" => false, "ticket.pdf" => true)
      end

      it "laisse sur place celui qui lâche ses fichiers sur un autre dossier" do
        post documents_files_path, params: { folder_id: contrats.id, files: [pdf], stay: "1" },
                                   headers: { "Referer" => documents_url }

        expect(response).to redirect_to(documents_url)
        expect(contrats.files.kept.pluck(:name)).to eq(["ticket.pdf"])
      end

      it "le dit quand rien n'est arrivé" do
        post documents_files_path, params: { folder_id: contrats.id }
        expect(flash[:alert]).to eq("Choisis au moins un fichier.")
      end
    end

    describe "écrire un nouveau document" do
      it "le crée vide dans le dossier, l'ouvre dans l'éditeur, et ne garde pas ce vide comme version" do
        post write_documents_files_path, params: { name: "Procédure 1.2", folder_id: contrats.id }

        document = contrats.files.kept.sole
        expect(document).to have_attributes(name: "Procédure 1.2.md", uploaded_by: sourcier, markdown?: true, text: "")
        expect(response).to redirect_to(documents_file_path(document, ecrire: 1))
        follow_redirect!
        expect(inertia.props).to include(writing: true, viewer: "markdown")

        patch content_documents_file_path(document), params: { text: "# Étape 1", base: document.file.blob.id }
        expect(document.reload.text).to eq("# Étape 1")
        expect(document.past_versions.count).to eq(0)
      end

      it "numérote un nom déjà pris, et n'ajoute pas l'extension deux fois" do
        2.times { post write_documents_files_path, params: { name: "Notes.md" } }
        expect(DocumentFile.kept.pluck(:name)).to contain_exactly("Notes.md", "Notes (2).md")
      end

      it "demande un nom" do
        expect { post write_documents_files_path, params: { name: "  " } }.not_to change(DocumentFile, :count)
        expect(flash[:alert]).to eq("Donne un nom au document.")
      end
    end

    it "renomme un fichier en gardant son extension" do
      file = add_file("scan001.pdf", folder: contrats)
      patch documents_file_path(file), params: { file: { name: "Contrat de bail" } }

      expect(file.reload.name).to eq("Contrat de bail.pdf")
      expect(flash[:notice]).to include("s’appelle maintenant « Contrat de bail.pdf »")
    end

    it "refuse de renommer un dossier comme son voisin" do
      DocumentFolder.create!(name: "Statuts", parent: admin)
      patch documents_folder_path(contrats), params: { folder: { name: "statuts" } }

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to include("existe déjà")
      expect(contrats.reload.name).to eq("Contrats")
    end

    describe "déplacer" do
      it "range une sélection de fichiers et de dossiers dans un autre dossier" do
        file = add_file("Bail.pdf")
        other = DocumentFolder.create!(name: "Archives")
        patch documents_move_path, params: { target_folder_id: other.id, file_ids: [file.id], folder_ids: [admin.id] }

        expect(response).to have_http_status(:see_other)
        expect(flash[:notice]).to eq("2 éléments déplacés dans « Archives ».")
        expect(file.reload.folder).to eq(other)
        expect(admin.reload.parent).to eq(other)
      end

      it "remonte à la racine" do
        patch documents_move_path, params: { target_folder_id: "root", folder_ids: [contrats.id] }
        expect(contrats.reload.parent).to be_nil
      end

      it "refuse de ranger un dossier dans un de ses sous-dossiers, et rien ne bouge" do
        file = add_file("Bail.pdf")
        patch documents_move_path, params: { target_folder_id: contrats.id, folder_ids: [admin.id], file_ids: [file.id] }

        expect(flash[:alert]).to include("sous-dossiers")
        expect(admin.reload.parent).to be_nil
        expect(file.reload.folder).to be_nil
      end
    end

    describe "la corbeille" do
      it "jette un dossier avec son contenu, le restaure d'un bloc" do
        file = add_file("Bail.pdf", folder: contrats)
        post documents_throw_path, params: { folder_ids: [admin.id] }

        expect(DocumentFolder.kept).to be_empty
        expect(file.reload).to be_trashed
        get documents_trash_path
        expect_inertia.to render_component("documents/trash/index")
        expect(names(:folders)).to eq(["Administratif"])
        expect(inertia.props[:files]).to be_empty

        patch documents_restore_path, params: { folder_ids: [admin.id] }
        expect(DocumentFolder.kept.pluck(:name)).to contain_exactly("Administratif", "Contrats")
        expect(file.reload).not_to be_trashed
      end

      it "ne montre plus un dossier jeté, et renvoie vers la corbeille" do
        Documents::Trash.new.put(folders: [contrats])
        get documents_folder_path(contrats)
        expect(response).to redirect_to(documents_trash_path)

        get documents_folder_path(admin)
        expect(inertia.props[:folders]).to be_empty
      end

      it "supprime définitivement, fichier compris" do
        file = add_file("Bail.pdf", folder: contrats)
        Documents::Trash.new.put(folders: [contrats])
        blob_id = file.file.blob.id

        perform_enqueued_jobs do
          delete documents_purge_path, params: { folder_ids: [contrats.id] }
        end

        expect(DocumentFolder.exists?(contrats.id)).to be(false)
        expect(DocumentFile.exists?(file.id)).to be(false)
        expect(ActiveStorage::Blob.exists?(blob_id)).to be(false)
        expect(admin.reload).not_to be_trashed
      end

      it "se vide d'un geste" do
        Documents::Trash.new.put(folders: [admin], files: [add_file("Vieux.pdf")])
        delete documents_purge_path(all: 1)
        expect(DocumentFolder.count + DocumentFile.count).to eq(0)
      end
    end

    describe "aperçu et téléchargement" do
      it "montre le PDF dans la page, servi par Claudy et pas par une adresse publique" do
        file = add_file("Statuts.pdf", folder: contrats)
        get documents_file_path(file)

        expect(response).to have_http_status(:ok)
        expect_inertia.to render_component("documents/files/show")
        expect(inertia.props[:viewer]).to eq("pdf")
        expect(inertia.props[:rawUrl]).to start_with(raw_documents_file_path(file))
        expect(response.body).not_to include("/rails/active_storage/")

        get raw_documents_file_path(file)
        expect(response.media_type).to eq("application/pdf")
        expect(response.headers["Content-Disposition"]).to start_with("inline")
      end

      it "télécharge sous le nom donné dans Claudy" do
        file = add_file("Statuts signés.pdf")
        get download_documents_file_path(file)

        expect(response).to have_http_status(:ok)
        expect(response.headers["Content-Disposition"]).to start_with("attachment").and include("Statuts%20sign%C3%A9s.pdf")
      end

      it "ne sert jamais en ligne un type qui exécuterait du code" do
        html_file = add_file("page.html", upload: Rack::Test::UploadedFile.new(StringIO.new("<script>alert(1)</script>"), "text/html", original_filename: "page.html"))
        get raw_documents_file_path(html_file)
        expect(response.headers["Content-Disposition"]).to start_with("attachment")
      end

      it "lit un fichier texte dans la page" do
        text = add_file("notes.txt", upload: Rack::Test::UploadedFile.new(StringIO.new("Clé du local : sous le pot"), "text/plain", original_filename: "notes.txt"))
        get documents_file_path(text)
        expect(inertia.props[:viewer]).to eq("text")
        expect(inertia.props[:text]).to eq("Clé du local : sous le pot")
      end
    end

    describe "un document Markdown" do
      let(:document) do
        add_file("Soins.md", folder: contrats, upload: Rack::Test::UploadedFile.new(StringIO.new("# Soins\n\n- brosser <script>alert(1)</script>\n"), "text/markdown", original_filename: "Soins.md"))
      end
      let(:base) { document.file.blob.id }

      it "se lit mis en forme, sans HTML brut" do
        get documents_file_path(document)

        expect(inertia.props[:viewer]).to eq("markdown")
        expect(inertia.props[:rawUrl]).to be_nil
        expect(inertia.props[:markdown]["html"]).to include("<li>brosser").and include(%(<h1 id="soins">Soins))
        expect(inertia.props[:markdown]["html"]).not_to include("<script>")
        expect(inertia.props[:markdown]["body"]).to start_with("# Soins")
        expect(inertia.props[:markdown]["versions"]).to eq([])
      end

      it "s'enregistre sur place et garde le contenu remplacé" do
        patch content_documents_file_path(document), params: { text: "# Soins\n\n- curer les pieds\n", base: base }

        expect(response).to redirect_to(documents_file_path(document))
        document.reload
        expect(document.text).to eq("# Soins\n\n- curer les pieds\n")
        expect(document.name).to eq("Soins.md")

        get documents_file_path(document)
        expect(inertia.props[:markdown]["modified"]).to include("par michael")
        version = inertia.props[:markdown]["versions"].sole
        get version["url"]
        expect(response.body).to include("brosser")
        expect(response.headers["Content-Disposition"]).to start_with("attachment")
      end

      it "range ses images avec lui, derrière l'accès à la section" do
        post images_documents_file_path(document), params: { image: png }
        expect(response).to have_http_status(:created)
        address = response.parsed_body["url"]
        expect(address).to eq("/documents/fichiers/#{document.id}/images/#{document.images.sole.blob_id}")

        patch content_documents_file_path(document), params: { text: "![Capture](#{address})", base: base }
        get documents_file_path(document)
        expect(inertia.props[:markdown]["html"]).to include(%(src="#{address}"))

        get address
        expect(response.media_type).to eq("image/png")
        sourcier.update!(access_roles: %w[kid])
        get address
        expect(response.media_type).not_to eq("image/png")
      end

      it "refuse ce qui n'est pas une image, même sous un nom d'image" do
        post images_documents_file_path(document), params: { image: fixture_file_upload(Rails.root.join("spec/fixtures/files/ticket.pdf"), "image/png") }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["error"]).to include("ni un JPEG")
        expect(document.reload.images).to be_empty
      end

      it "garde chaque version après plusieurs enregistrements" do
        perform_enqueued_jobs do
          %w[un deux trois].each { |text| patch content_documents_file_path(document), params: { text: text, base: document.reload.file.blob.id } }
        end

        expect(document.reload.text).to eq("trois")
        expect(document.past_versions.map { |version| version.download.force_encoding("UTF-8") }).to match_array([start_with("# Soins"), "un", "deux"])
      end

      it "refuse d'effacer ce qu'un autre a écrit entre-temps" do
        old = base
        patch content_documents_file_path(document), params: { text: "le premier", base: old }
        patch content_documents_file_path(document), params: { text: "le second", base: old }

        expect(document.reload.text).to eq("le premier")
        expect(document.past_versions.count).to eq(1)
      end

      it "ne crée pas de version quand rien n'a changé" do
        patch content_documents_file_path(document), params: { text: document.text, base: base }
        expect(document.reload.past_versions.count).to eq(0)
      end

      it "se télécharge en Markdown, en PDF ou en ODT" do
        get documents_file_path(document)
        expect(inertia.props[:file]["downloadUrl"]).to eq(download_documents_file_path(document))
        exports = inertia.props[:file]["exports"]

        get exports["pdf"]
        expect(response.media_type).to eq("application/pdf")
        expect(response.headers["Content-Disposition"]).to start_with("attachment").and include("Soins.pdf")
        expect(response.body).to start_with("%PDF")

        get exports["odt"]
        expect(response.media_type).to eq("application/vnd.oasis.opendocument.text")
        expect(response.headers["Content-Disposition"]).to include("Soins.odt")
      end

      it "n'écrit en PDF qu'un document Markdown" do
        get export_documents_file_path(add_file("Statuts.pdf"), as: "odt")
        expect(response).to have_http_status(:not_found)
      end

      it "ne modifie qu'un document Markdown" do
        file = add_file("Statuts.pdf")
        patch content_documents_file_path(file), params: { text: "x", base: file.file.blob.id }
        expect(file.reload.content_type).to eq("application/pdf")
      end
    end

    describe "transformer un document Word en Markdown" do
      %w[docx doc].each do |extension|
        it "lit un .#{extension}, garde l'original et l'adresse du document" do
          upload = fixture_file_upload(Rails.root.join("spec/fixtures/files/accueil.#{extension}"), "application/octet-stream")
          file = add_file("Accueil.#{extension.upcase}", folder: contrats, upload: upload)
          original = file.file.blob.checksum
          get documents_file_path(file)
          post inertia.props[:convertUrl]

          expect(response).to redirect_to(documents_file_path(file.reload))
          expect(flash[:notice]).to include("Accueil.md").and include("1 image n’a pas été reprise")
          expect(file).to have_attributes(name: "Accueil.md", markdown?: true)
          get documents_file_path(file)
          expect(inertia.props[:markdown]["html"]).to include("<strong>la cuisine</strong>")
          expect(inertia.props[:convertUrl]).to be_nil
          version = inertia.props[:markdown]["versions"].sole
          expect(version["label"]).to end_with("fichier #{extension.upcase}")
          get version["url"]
          expect(Digest::MD5.base64digest(response.body)).to eq(original)
          expect(response.headers["Content-Disposition"]).to include(".#{extension}")
        end
      end

      it "numérote le nom quand un .md du même nom existe déjà" do
        add_file("Accueil.md", folder: contrats)
        file = add_file("Accueil.docx", folder: contrats, upload: fixture_file_upload(Rails.root.join("spec/fixtures/files/accueil.docx")))
        post convert_documents_file_path(file)
        expect(file.reload.name).to eq("Accueil (2).md")
      end

      it "refuse un fichier illisible ou d'un autre type, sans y toucher" do
        fake = add_file("Faux.docx")
        post convert_documents_file_path(fake)
        expect(flash[:alert]).to include("n’a pas pu être transformé")
        expect(fake.reload.name).to eq("Faux.docx")

        post convert_documents_file_path(add_file("Statuts.pdf"))
        expect(flash[:alert]).to include("n’est pas un document Word")
      end
    end

    it "cherche par nom dans tous les dossiers, sans casse ni accents" do
      add_file("Procès-verbal AG 2026.pdf", folder: contrats)
      add_file("Facture.pdf")
      get documents_path(q: "proces verbal")

      expect(names(:files)).to eq(["Procès-verbal AG 2026.pdf"])
      expect(inertia.props[:files].first["detail"]).to include("Dans Administratif › Contrats")
    end

    it "trouve un document depuis la palette ⌘K" do
      add_file("Statuts coordonnés.pdf", folder: contrats)
      get command_search_path(q: "statuts")
      found = response.parsed_body["groups"].find { |group| group["label"] == "Documents" }["items"].sole
      expect(found["label"].map(&:first).join).to eq("Statuts coordonnés.pdf")
      expect(found["hint"]).to eq("PDF · dans Contrats")
    end
  end
end
