module Documents
  # Transformer un document Word (.docx ou .doc) en Markdown (Michael,
  # 2026-12-30) : il se lit et se modifie alors dans Claudy. Le document reste
  # le même, à la même adresse ; le fichier Word d'origine rejoint ses versions
  # précédentes, d'où il se télécharge.
  class ConvertWord
    class Refused < StandardError; end

    # Au-delà, le fichier est plein de photos, que le Markdown ne reprend pas.
    MAX_SIZE = 60.megabytes

    def initialize(file:, user:)
      @file = file
      @user = user
    end

    # Le nombre d'images restées dans l'original.
    def call
      raise Refused, "Ce fichier n’est pas un document Word." unless @file.word?
      raise Refused, "Ce document est trop gros pour être transformé ici." if @file.byte_size > MAX_SIZE

      @file.with_lock do
        original = @file.file.blob
        text, images = read(original)
        fresh = ActiveStorage::Blob.create_and_upload!(
          io: StringIO.new(text), filename: "#{File.basename(original.filename.to_s, '.*')}.md", content_type: "text/markdown",
          identify: false, metadata: { saved_by: @user&.id }
        )
        @file.past_versions.attach(original)
        @file.file.attach(fresh)
        @file.update!(name: DocumentFile.available_name("#{File.basename(@file.name, '.*')}.md", @file.document_folder_id, except: @file.id))
        images
      end
    end

    private

    def read(blob)
      text, images = Word.to_markdown(blob.download)
      raise Refused, "Ce document ne contient pas de texte à reprendre." if text.blank?
      raise Refused, "Ce texte est trop long pour être modifié ici." if text.bytesize > DocumentFile::MARKDOWN_MAX

      [text, images]
    rescue Word::ReadError => e
      raise Refused, "« #{@file.name} » n’a pas pu être transformé : #{e.message}."
    rescue NoMethodError, TypeError, ArgumentError, RangeError, IndexError, EncodingError => e
      # Un fichier hors norme : la personne garde son document, et nous la trace.
      Sentry.capture_exception(e)
      raise Refused, "« #{@file.name} » n’a pas pu être transformé : sa structure n’est pas reconnue."
    end
  end
end
