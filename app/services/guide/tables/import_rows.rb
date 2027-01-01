module Guide
  module Tables
    # Ajoute des lignes à un tableau du Guide, d'un import ou d'un « Annuler » :
    # tout ou rien. `rows` : [{ "values" => { id de colonne => valeur }, "position" => … }].
    # Les personnes écrites en toutes lettres sont reconnues une fois pour toutes
    # les lignes.
    class ImportRows
      def initialize(table, user:)
        @table = table
        @user = user
      end

      def call(rows)
        rows = Array(rows).map { |row| row.to_h.stringify_keys }
        if @table.rows.count + rows.size > GuideTable::MAX_ROWS
          raise(ActiveRecord::RecordInvalid, @table.tap { |table| table.errors.add(:base, "Un tableau compte #{GuideTable::MAX_ROWS} lignes au plus.") })
        end

        people = People.new
        created = ApplicationRecord.transaction do
          next_position = @table.rows.maximum(:position) || 0
          rows.map do |row|
            position = row["position"].to_i.positive? ? row["position"].to_i : (next_position += 1)
            @table.rows.create!(values: row["values"].to_h, position: position, people: people)
          end.tap { touch_table }
        end
        created
      end

      private

      def touch_table
        @table.update_columns(last_editor_id: @user&.id, updated_at: Time.current)
      end
    end
  end
end
