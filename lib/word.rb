# Lire un document Word (.docx ou .doc) et l'écrire en Markdown (Michael,
# 2026-12-30). Les deux lecteurs rendent la même chose : une suite de
# paragraphes et de tableaux, et la liste de ce qui n'a pas pu être repris.
#
# Pas de LibreOffice ni de Pandoc sur le serveur : un .docx est une archive de
# XML, un .doc un petit système de fichiers binaire, et tous deux se lisent ici.
module Word
  class ReadError < StandardError; end

  # `images` : combien d'images le Markdown ne reprend pas.
  Document = Struct.new(:blocks, :notes, :images, keyword_init: true)

  # `heading` : niveau du titre (1 à 6). `list` : `List` d'une ligne de liste.
  Paragraph = Struct.new(:runs, :heading, :list, keyword_init: true) do
    def text = runs.map(&:text).join
    def blank? = text.strip.empty?
  end

  # `format` : `:bullet`, `:number`, ou `nil` (sans puce). `label` : le modèle
  # du numéro (« %1. », « Article %1 »). `key` : les lignes d'une même liste
  # partagent leur compteur.
  List = Struct.new(:key, :level, :format, :label, :start, keyword_init: true)

  # `rows` : des lignes de cellules, chaque cellule étant une suite de blocs.
  Table = Struct.new(:rows, keyword_init: true)

  Run = Struct.new(:text, :bold, :italic, :strike, :href, keyword_init: true)

  # « HYPERLINK "https://…" » : la cible d'un champ de lien.
  HYPERLINK = /\A\s*HYPERLINK\s+(?:\\[a-z]\s+)*"([^"]+)"/i

  # Les signes des polices Wingdings et Symbol, que Word range dans la zone
  # privée d'Unicode (U+F000) : sans ces polices, on ne lit que des carrés.
  SIGNS = {
    0x20 => " ", 0x6F => "☐", 0xA8 => "☐", 0x71 => "☐", 0x72 => "☐", 0xFE => "☑", 0xFD => "☒", 0x78 => "☒", 0xFC => "✓", 0xFB => "✗",
    0xE0 => "→", 0xE8 => "→", 0xF0 => "→", 0xDF => "←", 0xE7 => "←", 0xAE => "→", 0xB7 => "•", 0xA7 => "•", 0x6E => "•", 0x6C => "•", 0x76 => "•", 0xD8 => "•"
  }.transform_keys { |code| [0xF000 + code].pack("U") }.freeze

  # Un signe inconnu disparaît.
  def self.signs(text) = text.gsub(/[\u{F000}-\u{F0FF}]/) { |sign| SIGNS.fetch(sign, "") }

  def self.read(content)
    content = content.to_s.b
    if content.start_with?("PK") then DocxReader.new(content).document
    elsif content.start_with?(OleFile::SIGNATURE) then DocReader.new(content).document
    else raise ReadError, "ce n’est pas un document Word lisible"
    end
  end

  def self.to_markdown(content)
    document = read(content)
    [MarkdownWriter.new(document).to_s, document.images]
  end
end
