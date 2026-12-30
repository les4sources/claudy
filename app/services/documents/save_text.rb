module Documents
  # Enregistrer un document Markdown modifié dans Claudy (Michael, 2026-12-30).
  # Le fichier reste un vrai fichier : on lui donne un nouveau contenu, et
  # l'ancien rejoint ses versions précédentes, téléchargeables sur sa page.
  #
  # `base` : le contenu que la personne avait sous les yeux en ouvrant
  # l'éditeur. S'il a changé entre-temps, on refuse plutôt que d'effacer le
  # travail d'un autre.
  class SaveText
    class Refused < StandardError; end

    def initialize(file:, user:)
      @file = file
      @user = user
    end

    # Vrai si le document a changé.
    def call(text:, base:)
      text = text.to_s.gsub(/\r\n?/, "\n")
      raise Refused, "Ce document ne se modifie pas dans Claudy." unless @file.markdown?
      raise Refused, "Ce texte est trop long pour être enregistré ici." if text.bytesize > DocumentFile::MARKDOWN_MAX

      @file.with_lock do
        current = @file.file.blob
        if current.id != base.to_i
          raise Refused, "Quelqu’un a modifié ce document pendant que tu écrivais. Copie ton texte, recharge la page, puis reporte tes changements."
        end
        next false if text == @file.text

        fresh = ActiveStorage::Blob.create_and_upload!(
          io: StringIO.new(text), filename: current.filename.to_s, content_type: "text/markdown",
          identify: false, metadata: { saved_by: @user&.id }
        )
        # Un document neuf commence vide : ce vide n'est pas une version à garder.
        @file.past_versions.attach(current) if current.byte_size.positive?
        @file.file.attach(fresh)
        true
      end
    end
  end
end
