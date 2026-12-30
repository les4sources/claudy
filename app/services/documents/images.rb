module Documents
  # Les images d'un document Markdown (Michael, 2026-12-30). Elles vivent avec lui
  # (`DocumentFile#images`) et son texte les cite par une adresse de Claudy, qui
  # vérifie l'accès : jamais une adresse publique d'Active Storage. Une image
  # retirée du texte reste attachée, les versions précédentes en ont besoin.
  #
  # L'écran les réduit avant l'envoi (`components/documents/images.ts`) : le
  # serveur de production n'a pas de quoi redimensionner une photo.
  module Images
    class Refused < StandardError; end

    TYPES = %w[image/png image/jpeg image/gif].freeze
    MAX_SIZE = 10.megabytes
    PATH = %r{\A/documents/fichiers/(\d+)[^/]*/images/(\d+)\z}
    private_constant :PATH

    module_function

    def add(file, upload)
      raise Refused, "Ce document ne se modifie pas dans Claudy." unless file.markdown?
      raise Refused, "Choisis une image." unless upload.respond_to?(:tempfile)
      raise Refused, "Cette image dépasse #{MAX_SIZE / 1.megabyte} Mo." if upload.size > MAX_SIZE

      # Le type se lit dans le contenu, pas dans ce que le navigateur annonce.
      type = Marcel::MimeType.for(upload.tempfile)
      raise Refused, "Cette image n’est ni un JPEG, ni un PNG, ni un GIF." unless TYPES.include?(type)

      upload.tempfile.rewind
      blob = ActiveStorage::Blob.create_and_upload!(io: upload.tempfile, filename: upload.original_filename, content_type: type, identify: false)
      file.images.attach(blob)
      blob
    end

    # L'image que cite un texte, ou `nil` si elle n'est pas dans Documents.
    def find(address)
      file_id, blob_id = address.to_s.match(PATH)&.captures
      return unless blob_id

      ActiveStorage::Attachment.find_by(record_type: "DocumentFile", record_id: file_id, name: "images", blob_id: blob_id)&.blob
    end
  end
end
