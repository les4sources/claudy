module Documents
  # Les factures d'avant Claudy (Michael, 2026-12-30), copiées du Drive dans
  # Documents : « Factures fournisseurs » et « Factures clients », un dossier
  # par année. Le nom d'un fichier commence par le numéro de la pièce dans
  # Winbooks (« 172 - Voo - 09-01-2023.pdf ») : c'est ce numéro qui la relie à
  # son écriture reprise (`LedgerDocument`, « winbooks:2023:ACHATS:172 »).
  #
  # Un numéro seul ne suffit pas : le tiers écrit dans le nom du fichier doit se
  # retrouver dans l'écriture, sinon rien n'est relié et la raison est dite.
  # Rien ne change au grand livre : c'est le fichier qui porte le lien.
  class InvoiceArchive
    FOLDERS = { purchases: "Factures fournisseurs", sales: "Factures clients" }.freeze
    JOURNALS = { purchases: "ACHATS", sales: "VENTES" }.freeze
    CREDIT_NOTES = { purchases: "NCACHA", sales: "NCVEN" }.freeze
    CREDIT_NOTE_FOLDER = /\Anotes? de credit\z/
    # Trop communs pour reconnaître quelqu'un.
    COMMON_WORDS = %w[note notes frais facture factures asbl srl sprl pro les des pour pdf que avec sources].freeze

    Result = Struct.new(:linked, :already, :skipped, keyword_init: true)

    # Le dossier des anciennes factures d'achat ou de vente, s'il existe.
    def self.folder(kind)
      DocumentFolder.kept.where(name: FOLDERS.fetch(kind)).order(:id).first
    end

    def call(apply: false)
      @result = Result.new(linked: [], already: 0, skipped: [])
      FOLDERS.each_key do |kind|
        root = self.class.folder(kind) or next
        root.children.kept.select { |year| year.name.match?(/\A20\d\d\z/) }.sort_by(&:name).each do |year|
          link_folder(year, "#{year.name}:#{JOURNALS[kind]}", apply)
          year.children.kept.select { |child| AccentFolding.fold(child.name).match?(CREDIT_NOTE_FOLDER) }.each do |notes|
            link_folder(notes, "#{year.name}:#{CREDIT_NOTES[kind]}", apply)
          end
        end
      end
      @result
    end

    private

    def link_folder(folder, prefix, apply)
      folder.files.kept.order(:name).each do |file|
        next @result.already += 1 if file.ledger_document_id

        number = file.name[/\A(\d+)/, 1]
        next skip(file, prefix, "pas de numéro au début du nom") unless number

        document = LedgerDocument.find_by(source_system: "winbooks", external_ref: "winbooks:#{prefix}:#{number.to_i}")
        next skip(file, prefix, "aucune pièce #{number}") unless document
        next skip(file, prefix, "la pièce #{number} est à « #{names(document).join(', ')} »") unless same_party?(file, document)

        file.update!(ledger_document: document) if apply
        @result.linked << "#{prefix} · #{file.name}"
      end
    end

    def skip(file, prefix, reason) = @result.skipped << "#{prefix} · #{file.name} : #{reason}"

    def names(document)
      parties = document.journal_entries.flat_map { |entry| entry.journal_lines.filter_map { |line| line.third_party&.name } }
      [*parties, document.label].uniq
    end

    # « ArtsEmoi » et « Arts Emoi ASBL » : on compare sans espaces ni accents.
    def same_party?(file, document)
      words = AccentFolding.fold(File.basename(file.name, ".*")).scan(/[a-z]{3,}/) - COMMON_WORDS
      haystack = names(document).map { |name| AccentFolding.fold(name).gsub(/[^a-z]/, "") }
      words.any? { |word| haystack.any? { |name| name.include?(word) } }
    end
  end
end
