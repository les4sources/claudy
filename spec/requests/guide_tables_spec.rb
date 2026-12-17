require "rails_helper"

# Les tableaux d'une section du Guide (Michael 2026-12-17) : la section en
# React, les gestes de la grille en JSON, l'import et l'export.
RSpec.describe "Tableaux du Guide", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:sourcier) { User.create!(email: "michael@les4sources.be", password: "password123", access_roles: %w[sourcier], new_interface: true) }
  let(:kid) { User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid], new_interface: true) }
  let!(:section) { GuideChapter.create!(title: "Passation Mag & Seb", access_roles: %w[kid]) }
  let!(:seb) { Human.create!(name: "Sébastien Durand") }
  let(:columns) do
    [
      { id: "pole", name: "Service/pôle", type: "select", options: [{ label: "technique", tint: "blue" }] },
      { id: "tache", name: "Tâches", type: "long" },
      { id: "qui", name: "Suivi actuel", type: "person" },
      { id: "doc", name: "Doc procédure", type: "link" }
    ]
  end

  def json = response.parsed_body

  def create_table(rows: [])
    post guide_chapter_tables_path(section), params: { title: "Transmission", description: "À compléter", columns: columns,
                                                       frozen_columns: 1, rows: rows }, as: :json
    GuideTable.find(json["id"])
  end

  context "en écriture (Sourcier)" do
    before { sign_in sourcier }

    it "crée un tableau avec ses lignes et reconnaît les personnes écrites en toutes lettres" do
      table = create_table(rows: [{ values: { pole: "technique", tache: "gestion des pannes", qui: "Seb" } },
                                  { values: { pole: "accueil", qui: "Mag et Seb", inconnue: "x" } }])

      expect(response).to have_http_status(:created)
      expect(json).to include("title" => "Transmission", "frozenColumns" => 1)
      expect(json["columns"].map { |c| c["width"] }).to eq([170, 300, 160, 200])
      expect(table.rows.map(&:values)).to eq([
        { "pole" => "technique", "tache" => "gestion des pannes", "qui" => [seb.id] },
        { "pole" => "accueil", "qui" => ["Mag", seb.id] }
      ])
      expect(table.created_by).to eq(sourcier)
    end

    it "modifie une cellule, ajoute et retire des lignes, puis les remet" do
      table = create_table(rows: [{ values: { tache: "poules" } }, { values: { tache: "cochons" } }])
      first, second = table.rows.to_a

      patch guide_table_row_path(table, first), params: { values: { qui: [seb.id, "Mag"], doc: "https://exemple.be" } }, as: :json
      expect(response).to have_http_status(:ok)
      expect(first.reload.values).to eq("tache" => "poules", "qui" => [seb.id, "Mag"], "doc" => "https://exemple.be")

      patch guide_table_row_path(table, first), params: { values: { doc: "" } }, as: :json
      expect(first.reload.values).not_to have_key("doc")

      post guide_table_rows_path(table), params: { values: {} }, as: :json
      expect(json["position"]).to eq(3)

      post destroy_many_guide_table_rows_path(table), params: { ids: [first.id, second.id] }, as: :json
      expect(table.rows.count).to eq(1)

      post import_guide_table_rows_path(table), params: { rows: [{ position: 1, values: { tache: "poules" } }] }, as: :json
      expect(table.rows.reload.map { |row| row.values["tache"] }).to eq(["poules", nil])
      expect(table.reload.last_editor).to eq(sourcier)
    end

    it "change les colonnes : un retrait emporte les valeurs, un changement de type les convertit" do
      table = create_table(rows: [{ values: { pole: "technique", tache: "Seb", qui: "Seb" } }])
      nouvelles = [columns[0], columns[1].merge(type: "person"), columns[2].merge(type: "text")]

      patch guide_table_path(table), params: { title: "Passation", columns: nouvelles, frozen_columns: 5 }, as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include("title" => "Passation", "frozenColumns" => 3)
      expect(table.rows.first.reload.values).to eq("pole" => "technique", "tache" => [seb.id], "qui" => "Sébastien Durand")
    end

    it "refuse une colonne sans nom" do
      table = create_table
      patch guide_table_path(table), params: { columns: [{ id: "a1", name: " ", type: "text" }] }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include("nom")
    end

    it "commente une ligne, crée un chapitre depuis une cellule, exporte et retire le tableau" do
      table = create_table(rows: [{ values: { tache: "poules", qui: "Seb" } }])
      row = table.rows.first

      post comment_guide_table_row_path(table, row), params: { body: "Voir avec Mag" }, as: :json
      expect(json).to include("body" => "Voir avec Mag")
      expect(json["author"]).to include("name")

      post create_page_guide_table_path(table), params: { title: "Gérer les poules" }, as: :json
      expect(response).to have_http_status(:created)
      page = GuidePage.find(json["id"])
      expect(page.chapter).to eq(section)
      expect(page.revisions.last.summary).to eq("Créé depuis le tableau « Transmission »")

      get export_guide_table_path(table)
      expect(response.media_type).to eq("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet")
      sheet = Xlsx::Reader.call(response.body).first
      expect(sheet.rows[1]).to eq(["Service/pôle", "Tâches", "Suivi actuel", "Doc procédure"])
      expect(sheet.rows[2]).to eq([nil, "poules", "Sébastien Durand"])

      delete guide_table_path(table)
      expect(response).to have_http_status(:no_content)
      expect(GuideTable.find_by(id: table.id)).to be_nil
    end

    it "lit un fichier pour l'aperçu, et refuse un ancien .xls" do
      csv = Rack::Test::UploadedFile.new(StringIO.new("Pôle;Qui\ntechnique;Seb\n"), "text/csv", original_filename: "Passation.csv")
      post preview_guide_tables_path, params: { file: csv }
      expect(json).to include("title" => "Passation", "sheets" => [{ "name" => "CSV", "rows" => [%w[Pôle Qui], %w[technique Seb]] }])

      xls = Rack::Test::UploadedFile.new(StringIO.new("xx"), "application/vnd.ms-excel", original_filename: "vieux.xls")
      post preview_guide_tables_path, params: { file: xls }
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(".xlsx")
    end

    it "montre les tableaux de la section, avec les personnes et les chapitres qu'on peut citer" do
      create_table(rows: [{ values: { qui: "Seb" } }])
      get guide_chapter_path(section)

      expect_inertia.to render_component("guide/chapters/show")
      table = inertia.props[:tables].first
      expect(table).to include("title" => "Transmission", "frozenColumns" => 1)
      expect(table["rows"].first["values"]).to eq("qui" => [seb.id])
      expect(table["urls"]["export"]).to eq(export_guide_table_path(table["id"]))
      expect(inertia.props[:people]).to include(include("id" => seb.id, "name" => "Sébastien Durand", "active" => true))
      expect(inertia.props[:canWrite]).to be(true)
    end
  end

  context "en lecture (Kid)" do
    let!(:table) do
      GuideTable.create!(chapter: section, title: "Transmission", columns: columns).tap do |t|
        t.rows.create!(values: { "tache" => "poules" })
      end
    end

    before { sign_in kid }

    it "lit et exporte, mais ne modifie rien" do
      get guide_chapter_path(section)
      expect(inertia.props[:canWrite]).to be(false)
      expect(inertia.props[:tables].first["rows"].size).to eq(1)

      get export_guide_table_path(table)
      expect(response).to have_http_status(:ok)

      patch guide_table_row_path(table, table.rows.first), params: { values: { tache: "x" } }, as: :json
      expect(response).to have_http_status(:forbidden)
      post guide_chapter_tables_path(section), params: { title: "X", columns: [] }, as: :json
      expect(response).to have_http_status(:forbidden)
    end

    it "ne voit pas le tableau d'une section qui lui est fermée" do
      section.update!(access_roles: [])
      get export_guide_table_path(table)
      expect(response).to have_http_status(:not_found)
    end
  end

  it "ne retire pas une section qui garde un tableau" do
    sign_in sourcier
    GuideTable.create!(chapter: section, title: "Transmission", columns: columns)
    delete guide_chapter_path(section)
    expect(response).to redirect_to(edit_guide_chapter_path(section))
    expect(GuideChapter.find_by(id: section.id)).to be_present
  end
end
