require "csv"
require Rails.root.join("lib/xlsx/reader")
require Rails.root.join("lib/ods/reader")

module Guide
  module Tables
    # Lit un fichier déposé pour un tableau du Guide : Excel (.xlsx),
    # LibreOffice (.ods) ou CSV. Rend ses feuilles, chacune en lignes de texte
    # (lignes entièrement vides retirées), pour l'aperçu de l'import : c'est
    # la page qui choisit la ligne des titres et le type de chaque colonne.
    class FileReader
      class Unreadable < StandardError; end

      Sheet = Struct.new(:name, :rows, keyword_init: true)

      MAX_BYTES = 10 * 1024 * 1024
      MAX_ROWS = GuideTable::MAX_ROWS + 50
      MAX_COLUMNS = GuideTable::MAX_COLUMNS

      def self.call(content, filename) = new(content, filename).sheets

      def initialize(content, filename)
        @content = content.to_s.b
        @extension = File.extname(filename.to_s).downcase.delete_prefix(".")
      end

      def sheets
        raise Unreadable, "Le fichier est trop gros (10 Mo au plus)." if @content.bytesize > MAX_BYTES

        sheets = case @extension
                 when "xlsx", "xlsm" then from_workbook(Xlsx::Reader.call(@content))
                 when "ods" then from_workbook(Ods::Reader.call(@content))
                 when "csv", "tsv", "txt" then [Sheet.new(name: "CSV", rows: compact(csv_rows))]
                 when "xls" then raise Unreadable, "Les anciens fichiers Excel (.xls) ne se lisent pas : " \
                                                   "enregistre-le en .xlsx ou en .ods, puis recommence."
                 else raise Unreadable, "Ce type de fichier ne se lit pas : dépose un .xlsx, un .ods ou un .csv."
                 end
        sheets = sheets.reject { |sheet| sheet.rows.empty? }
        raise Unreadable, "Ce fichier ne contient aucune donnée." if sheets.empty?

        sheets
      rescue Xlsx::ReadError, Ods::ReadError, CSV::MalformedCSVError => e
        raise Unreadable, e.message
      end

      private

      def from_workbook(sheets)
        sheets.reject(&:hidden).map do |sheet|
          rows = sheet.rows.sort_by(&:first).map { |_, cells| cells.map { |value| text(value) } }
          Sheet.new(name: sheet.name.to_s, rows: compact(rows))
        end
      end

      def compact(rows)
        rows.first(MAX_ROWS).filter_map do |cells|
          cells = Array(cells).first(MAX_COLUMNS).map { |value| value.to_s.strip }
          cells.pop while cells.any? && cells.last.empty?
          cells if cells.any?
        end
      end

      def text(value)
        case value
        when nil then ""
        when true then "Oui"
        when false then "Non"
        when BigDecimal then value.frac.zero? ? value.to_i.to_s : value.to_s("F")
        else value.to_s
        end
      end

      def csv_rows
        text = @content.dup.force_encoding("UTF-8")
        text = @content.dup.force_encoding("Windows-1252").encode("UTF-8") unless text.valid_encoding?
        text = text.delete_prefix("\uFEFF")
        first = text.lines.first.to_s
        separator = [";", "\t", ","].max_by { |candidate| first.count(candidate) }
        CSV.parse(text, col_sep: separator, liberal_parsing: true)
      end
    end
  end
end
