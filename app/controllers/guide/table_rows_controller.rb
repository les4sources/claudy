module Guide
  # Les lignes d'un tableau du Guide et leurs commentaires, en JSON pour la
  # grille React : ajouter, modifier une ou plusieurs cellules, retirer,
  # importer des lignes (ou les remettre après « Annuler »), commenter.
  class TableRowsController < BaseController
    before_action :require_writer_json!
    before_action :set_table
    before_action :set_row, only: %i[update destroy comment]

    rescue_from ActiveRecord::RecordNotFound do
      head :not_found
    end

    def create
      row = Guide::Tables::ImportRows.new(@table, user: current_user).call([row_params]).first
      render json: camel(Guide::Tables::Payload.row(row)), status: :created
    rescue ActiveRecord::RecordInvalid => e
      refuse(e.record)
    end

    # Plusieurs lignes d'un coup : un import dans un tableau existant, ou les
    # lignes retirées qu'« Annuler » remet à leur place.
    def import
      rows = Array(params[:rows]).map { |row| row.permit(:position, values: {}).to_h }
      created = Guide::Tables::ImportRows.new(@table, user: current_user).call(rows)
      render json: { rows: created.map { |row| camel(Guide::Tables::Payload.row(row)) } }, status: :created
    rescue ActiveRecord::RecordInvalid => e
      refuse(e.record)
    end

    # Les cellules reçues remplacent les leurs ; les autres ne bougent pas.
    def update
      values = @row.values.merge(params.permit(values: {}).to_h.fetch("values", {}).transform_keys(&:to_s))
      if @row.update(values: values)
        touch_table
        render json: camel(Guide::Tables::Payload.row(@row.reload))
      else
        refuse(@row)
      end
    end

    def destroy
      @row.destroy!
      touch_table
      head :no_content
    end

    def destroy_many
      ids = Array(params[:ids]).map(&:to_i)
      @table.rows.where(id: ids).destroy_all
      touch_table
      head :no_content
    end

    def comment
      comment = @row.comments.new(user: current_user, body: params[:body].to_s.strip)
      if comment.save
        render json: camel(Guide::Tables::Payload.comment(comment)), status: :created
      else
        refuse(comment)
      end
    end

    private

    def camel(hash) = Guide::Tables::Payload.camel(hash)

    def set_table
      @table = GuideTable.readable_by(current_user).find(params[:table_id].to_i)
    end

    def set_row
      @row = @table.rows.find(params[:id].to_i)
    end

    def row_params = params.permit(:position, values: {}).to_h

    def touch_table
      @table.update_columns(last_editor_id: current_user.id, updated_at: Time.current)
    end

    def require_writer_json!
      head :forbidden unless guide_writer?
    end

    def refuse(record)
      render json: { error: record.errors.full_messages.to_sentence.presence || "La ligne n'a pas pu être enregistrée." },
             status: :unprocessable_content
    end
  end
end
