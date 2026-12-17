module Guide
  # Les tableaux d'une section du Guide (Michael 2026-12-17). L'écran est la
  # section elle-même (`guide/chapters#show`, React) ; ce contrôleur répond à
  # ses gestes en JSON : créer, renommer, changer les colonnes, retirer,
  # exporter, lire un fichier pour l'aperçu d'un import, créer un chapitre
  # depuis une cellule « Lien ou chapitre ».
  class TablesController < BaseController
    before_action :require_writer_json!, except: :export
    before_action :set_table, only: %i[update destroy export create_page]

    rescue_from ActiveRecord::RecordNotFound do
      head :not_found
    end

    def create
      chapter = readable_chapters.find(params[:chapter_id].to_i)
      table = chapter.tables.new(created_by: current_user, last_editor: current_user)
      saved = ApplicationRecord.transaction do
        Guide::Tables::SaveColumns.new(table, user: current_user).call(table_params) || raise(ActiveRecord::Rollback)
        Guide::Tables::ImportRows.new(table, user: current_user).call(rows_param) if rows_param.any?
        true
      end
      return refuse(table) unless saved

      render json: Guide::Tables::Payload.camel(Guide::Tables::Payload.new(table.reload).call), status: :created
    rescue ActiveRecord::RecordInvalid => e
      refuse(e.record)
    end

    def update
      if Guide::Tables::SaveColumns.new(@table, user: current_user).call(table_params)
        render json: Guide::Tables::Payload.camel(Guide::Tables::Payload.new(@table.reload).call)
      else
        refuse(@table)
      end
    end

    def destroy
      @table.update_columns(last_editor_id: current_user.id)
      @table.soft_delete!(validate: false)
      head :no_content
    end

    def export
      exporter = Guide::Tables::Export.new(@table)
      send_data exporter.call, filename: exporter.filename,
                               type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    end

    # L'aperçu d'un import : les feuilles du fichier, en lignes de texte.
    def preview
      file = params.require(:file)
      sheets = Guide::Tables::FileReader.call(file.read, file.original_filename)
      render json: {
        filename: file.original_filename,
        title: File.basename(file.original_filename.to_s, ".*").first(120),
        sheets: sheets.map { |sheet| { name: sheet.name, rows: sheet.rows } }
      }
    rescue Guide::Tables::FileReader::Unreadable => e
      render json: { error: e.message }, status: :unprocessable_content
    end

    # « Créer le chapitre « X » » depuis une cellule : un chapitre vide dans la
    # section du tableau, à écrire plus tard.
    def create_page
      page = @table.chapter.pages.new
      if Guide::SavePage.new(page, user: current_user).call(title: params[:title].to_s.strip, body: "",
                                                            summary: "Créé depuis le tableau « #{@table.title} »")
        render json: Guide::SectionProps.page_link(page), status: :created
      else
        render json: { error: page.errors.full_messages.to_sentence }, status: :unprocessable_content
      end
    end

    private

    def set_table
      @table = GuideTable.readable_by(current_user).find(params[:id].to_i)
    end

    def require_writer_json!
      head :forbidden unless guide_writer?
    end

    def refuse(record)
      render json: { error: record.errors.full_messages.to_sentence.presence || "Le tableau n'a pas pu être enregistré." },
             status: :unprocessable_content
    end

    def table_params
      params.permit(:title, :description, :frozen_columns, columns: [:id, :name, :type, :width, { options: %i[label tint] }])
            .to_h
    end

    def rows_param
      @rows_param ||= Array(params[:rows]).map { |row| row.permit(:position, values: {}).to_h }
    rescue ActionController::UnpermittedParameters
      []
    end
  end
end
