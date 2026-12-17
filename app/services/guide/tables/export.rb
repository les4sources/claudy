require Rails.root.join("lib/xlsx/writer")

module Guide
  module Tables
    # Un tableau du Guide en classeur Excel : les colonnes dans l'ordre de
    # l'écran, les personnes par leur nom, un chapitre du Guide par son titre.
    class Export
      def initialize(table)
        @table = table
      end

      def filename = "#{@table.title.parameterize.presence || 'tableau'}.xlsx"

      def call
        columns = @table.columns
        Xlsx::Writer.call(
          sheet: @table.title,
          header: columns.map { |column| column["name"] },
          rows: @table.rows.map { |row| columns.map { |column| text(column, row.values[column["id"]]) } },
          widths: columns.map { |column| (column["width"] / 7.0).round },
          frozen: @table.frozen_columns
        )
      end

      private

      def text(column, value)
        return "" if value.blank?

        case column["type"]
        when "person" then Array(value).map { |person| person.is_a?(Integer) ? names[person] : person }.compact.join(", ")
        when "link" then link_text(value)
        else value.to_s
        end
      end

      def link_text(value)
        id = value.to_s[/\Aguide:(\d+)\z/, 1]
        id ? (pages[id.to_i] || value) : value
      end

      def names
        @names ||= Human.including_inactive.where(id: ids_of("person")).pluck(:id, :name).to_h
      end

      def pages
        @pages ||= GuidePage.where(id: @table.rows.flat_map { |row| row.values.values }
                                                .grep(/\Aguide:\d+\z/).map { |value| value.delete_prefix("guide:").to_i })
                            .pluck(:id, :title).to_h
      end

      def ids_of(type)
        ids = @table.columns.select { |column| column["type"] == type }.map { |column| column["id"] }
        @table.rows.flat_map { |row| ids.flat_map { |id| Array(row.values[id]) } }.grep(Integer).uniq
      end
    end
  end
end
