require "zip"
require "nokogiri"
require "stringio"

module Ods
  class ReadError < StandardError; end

  # Un lecteur de classeur OpenDocument (.ods, LibreOffice) réduit à ce qu'un
  # tableau du Guide demande : les feuilles, leurs lignes et le texte de chaque
  # cellule, TEL QU'IL S'AFFICHE (« 50,00 € », « 12/03/2026 »). Même forme que
  # `Xlsx::Reader` : `rows` = { numéro de ligne => [A, B, …] }, lignes vides omises.
  #
  # Un .ods est une archive zip ; tout est dans `content.xml`. LibreOffice
  # compresse les cellules et lignes identiques (`number-columns-repeated`,
  # `number-rows-repeated`, jusqu'au million pour les lignes vides de la fin) :
  # seules les cellules qui portent une valeur sont dépliées.
  class Reader
    Sheet = Struct.new(:name, :hidden, :rows, keyword_init: true)

    NS = {
      "office" => "urn:oasis:names:tc:opendocument:xmlns:office:1.0",
      "table" => "urn:oasis:names:tc:opendocument:xmlns:table:1.0",
      "text" => "urn:oasis:names:tc:opendocument:xmlns:text:1.0"
    }.freeze
    MAX_ENTRY_BYTES = 50 * 1024 * 1024
    # Au-delà, ce sont les cellules vides de la fin d'une feuille.
    MAX_COLUMNS = 1000

    def self.call(content) = new(content).sheets

    def initialize(content)
      @content = content.to_s.b
    end

    def sheets
      raise ReadError, "Ce fichier n'est pas un classeur OpenDocument (.ods)." unless @content.start_with?("PK")

      doc = nil
      Zip::File.open_buffer(StringIO.new(@content)) do |zip|
        entry = zip.find_entry("content.xml") or raise ReadError, "Le classeur .ods n'a pas de contenu."
        raise ReadError, "Le classeur .ods est anormalement gros." if entry.size > MAX_ENTRY_BYTES

        doc = Nokogiri::XML(entry.get_input_stream.read)
      end
      doc.xpath("//office:spreadsheet/table:table", NS).map do |table|
        Sheet.new(name: attr(table, "name"), hidden: false, rows: read_rows(table))
      end
    rescue Zip::Error => e
      raise ReadError, "Le classeur .ods est illisible : #{e.message}"
    end

    private

    def attr(node, name, prefix = "table") = node.attribute_with_ns(name, NS.fetch(prefix))&.value

    def read_rows(table)
      rows = {}
      number = 0
      table.xpath(".//table:table-row", NS).each do |row|
        repeat = attr(row, "number-rows-repeated").to_i.clamp(1, 1_048_576)
        cells = read_cells(row)
        if cells.any?
          repeat.clamp(1, 100).times { |offset| rows[number + offset + 1] = cells.dup }
        end
        number += repeat
      end
      rows
    end

    def read_cells(row)
      cells = []
      column = 0
      row.xpath("table:table-cell|table:covered-table-cell", NS).each do |cell|
        repeat = attr(cell, "number-columns-repeated").to_i.clamp(1, MAX_COLUMNS)
        value = cell_value(cell)
        if value && column < MAX_COLUMNS
          repeat.times { |offset| cells[column + offset] = value if column + offset < MAX_COLUMNS }
        end
        column += repeat
      end
      cells
    end

    def cell_value(cell)
      text = cell.xpath("text:p", NS).map { |paragraph| paragraph_text(paragraph) }.join("\n")
      text = text.strip
      return text unless text.empty?

      raw = %w[value date-value boolean-value].lazy.map { |name| attr(cell, name, "office") }.find(&:present?)
      raw.presence
    end

    def paragraph_text(node)
      node.children.map do |child|
        if child.text?
          child.text
        elsif child.name == "s"
          " " * (attr(child, "c", "text") || 1).to_i.clamp(1, 100)
        elsif child.name == "tab"
          "\t"
        elsif child.name == "line-break"
          "\n"
        else
          paragraph_text(child)
        end
      end.join
    end
  end
end
