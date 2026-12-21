module Guide
  module Tables
    # Ce qu'un écran React reçoit d'un tableau du Guide : colonnes, lignes,
    # commentaires et adresses de ses gestes. Les clés passent en camelCase
    # (`Payload.camel`) ; les identifiants de colonne n'ont ni tiret ni
    # soulignement, ils traversent tels quels.
    class Payload
      include Rails.application.routes.url_helpers

      TONES = %w[o g b y sand].freeze

      def self.camel(hash) = hash.deep_transform_keys { |key| key.to_s.camelize(:lower) }

      def self.person(name, id: nil, photo_url: nil)
        name = name.to_s
        {
          id: id,
          name: name,
          initials: name.split(/[\s-]+/).first(2).map { |part| part[0] }.join.upcase.presence || "?",
          tone: TONES[name.sum % TONES.size],
          photo_url: photo_url
        }
      end

      def self.human(human)
        photo = (human.photo_url(:thumb) if human.respond_to?(:photo?) && human.photo?)
        person(human.name, id: human.id, photo_url: photo)
      end

      def self.user(user)
        return nil if user.nil?

        human = user.linked_human
        human ? self.human(human).merge(id: nil) : person(user.display_name)
      end

      def initialize(table)
        @table = table
      end

      def call
        {
          id: @table.id,
          title: @table.title,
          description: @table.description.to_s,
          columns: @table.columns.map { |column| column_props(column) },
          frozen_columns: @table.frozen_columns,
          rows: @table.rows.includes(comments: { user: :human }).map { |row| self.class.row(row) },
          editor: self.class.user(@table.last_editor || @table.created_by),
          edited_on: I18n.l(@table.updated_at.to_date, format: :long),
          urls: {
            update: guide_table_path(@table),
            rows: guide_table_rows_path(@table),
            import: import_guide_table_rows_path(@table),
            destroy_rows: destroy_many_guide_table_rows_path(@table),
            export: export_guide_table_path(@table),
            history: nil
          }
        }
      end

      def self.row(row)
        {
          id: row.id,
          position: row.position,
          values: row.values,
          comments: row.comments.map { |comment| comment(comment) }
        }
      end

      def self.comment(comment)
        {
          id: comment.id,
          author: user(comment.user) || person("Quelqu'un"),
          body: comment.body,
          at: I18n.l(comment.created_at, format: "%-d %B à %H:%M")
        }
      end

      private

      # `options` garde ses clés d'origine : `label`, `tint`.
      def column_props(column)
        {
          id: column["id"],
          name: column["name"],
          type: column["type"],
          options: column["options"],
          width: column["width"]
        }
      end
    end
  end
end
