module Guide
  module Tables
    # Enregistre le titre, la description et les colonnes d'un tableau du Guide.
    # Les lignes suivent : une colonne retirée emporte ses valeurs, une colonne
    # qui change de type convertit les siennes (texte → personnes : « Mag et
    # Seb » devient deux personnes ; personnes → texte : leurs noms ; vers une
    # liste de choix : chaque valeur devient une option).
    class SaveColumns
      def initialize(table, user:)
        @table = table
        @user = user
      end

      def call(attributes)
        attributes = attributes.to_h.symbolize_keys
        before = @table.columns.to_h { |column| [column["id"], column["type"]] }
        @table.assign_attributes(attributes.slice(:title, :description, :columns, :frozen_columns).compact)
        @table.last_editor = @user

        ApplicationRecord.transaction do
          @table.save!
          after = @table.columns.to_h { |column| [column["id"], column["type"]] }
          drop_values(before.keys - after.keys)
          changed = after.select { |id, type| before.key?(id) && before[id] != type }
          convert(changed, before) if changed.any?
        end
        true
      rescue ActiveRecord::RecordInvalid
        false
      end

      private

      def drop_values(ids)
        return if ids.empty?

        @table.rows.update_all([ "values = values - ARRAY[?]::text[]", ids ])
      end

      def convert(changed, before)
        names = nil
        people = nil
        added_options = Hash.new { |hash, id| hash[id] = [] }

        @table.rows.each do |row|
          values = row.values.dup
          changed.each do |id, type|
            value = values[id]
            next if value.blank?

            if type == "person"
              values[id] = value
              people ||= People.new
            elsif before[id] == "person"
              names ||= Human.including_inactive.where(id: person_ids).pluck(:id, :name).to_h
              values[id] = Array(value).map { |person| person.is_a?(Integer) ? names[person] : person }.compact.join(", ")
            end
            added_options[id] << values[id].to_s if type == "select"
          end
          row.people = people
          row.values = values
          row.save! if row.changed? || changed.value?("person")
        end
        add_options(added_options)
      end

      def person_ids
        @table.rows.flat_map { |row| row.values.values.select { |value| value.is_a?(Array) }.flatten }.grep(Integer).uniq
      end

      def add_options(added)
        return if added.empty?

        columns = @table.columns.map do |column|
          labels = added.fetch(column["id"], [])
          next column if labels.empty?

          existing = column["options"].map { |option| option["label"] }
          fresh = labels.uniq - existing
          options = column["options"] + fresh.each_with_index.map do |label, index|
            { "label" => label, "tint" => GuideTable::TINTS[(existing.size + index) % GuideTable::TINTS.size] }
          end
          column.merge("options" => options)
        end
        @table.update!(columns: columns)
      end
    end
  end
end
