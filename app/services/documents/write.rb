module Documents
  # Commencer un document dans Claudy (Michael, 2026-12-30) : un fichier Markdown
  # vide, qu'on remplit ensuite dans l'éditeur. Un nom déjà pris est numéroté,
  # comme pour un envoi.
  class Write
    def initialize(folder:, user:)
      @folder = folder
      @user = user
    end

    # Le nouveau `DocumentFile`, pas enregistré si son nom ne convient pas.
    def call(name)
      title = name.to_s.squish.delete("/\\").sub(/\.(md|markdown)\z/i, "").strip
      file = DocumentFile.new(folder: @folder, uploaded_by: @user)
      return file.tap(&:validate) if title.empty?

      file.name = DocumentFile.available_name("#{title}.md", @folder&.id)
      file.file.attach(io: StringIO.new(""), filename: file.name, content_type: "text/markdown", identify: false)
      file.tap(&:save)
    end
  end
end
