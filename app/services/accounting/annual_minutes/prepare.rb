module Accounting
  module AnnualMinutes
    # Poser le PV dans Documents › Gouvernance › PV annuels, en Markdown : il s'y
    # relit, s'y complète et s'y télécharge en PDF ou en ODT. Préparer deux fois
    # le même exercice fait un second document, jamais un écrasement : le premier
    # a pu être complété en séance.
    class Prepare
      FOLDERS = ["Gouvernance", "PV annuels"].freeze

      def self.base_name(fiscal_year) = "PV comptes #{fiscal_year.label} - #{fiscal_year.legal_entity.name}".delete("/\\").first(160)

      # Les PV déjà préparés pour cet exercice, le plus récent d'abord.
      def self.existing(fiscal_year)
        folder = FOLDERS.reduce(nil) { |parent, name| find_folder(name, parent) || (return DocumentFile.none) }
        pattern = "#{DocumentFile.sanitize_sql_like(base_name(fiscal_year))}%.md"
        DocumentFile.kept.where(document_folder_id: folder.id).where("document_files.name LIKE ?", pattern).order(created_at: :desc)
      end

      def self.find_folder(name, parent)
        DocumentFolder.kept.where(parent_id: parent&.id).find { |one| AccentFolding.fold(one.name) == AccentFolding.fold(name) }
      end

      def initialize(meeting:, user:)
        @meeting = meeting
        @user = user
      end

      # Le `DocumentFile` créé.
      def call
        text = Document.new(@meeting).to_markdown
        DocumentFile.transaction do
          folder = FOLDERS.reduce(nil) do |parent, name|
            self.class.find_folder(name, parent) || DocumentFolder.create!(name: name, parent: parent, created_by: @user)
          end
          name = DocumentFile.available_name("#{self.class.base_name(@meeting.fiscal_year)}.md", folder.id)
          file = DocumentFile.new(name: name, folder: folder, uploaded_by: @user)
          file.file.attach(io: StringIO.new(text), filename: name, content_type: "text/markdown", identify: false)
          file.save!
          remember
          file
        end
      end

      private

      # Pour l'an prochain : ce qui ne change guère. Ni les présences, ni les
      # dates ; et aucun nom pour la société simple, dont les associés ne sont
      # pas publics.
      def remember
        entity = @meeting.fiscal_year.legal_entity
        kept = %i[place seat company_number]
        kept += %i[chair secretary] if AnnualMinutes.rules(entity).remembers_people
        defaults = kept.index_with { |name| @meeting.public_send(name).to_s }
        defaults[:people] = @meeting.people.map { |person| { name: person.name, shares: person.shares } } if AnnualMinutes.rules(entity).remembers_people
        entity.update!(minutes_defaults: defaults)
      end
    end
  end
end
