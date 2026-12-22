require "zip"
require "stringio"
require "erb"

module Xlsx
  # Écrit un classeur Excel (.xlsx) : par feuille, une ligne de titres en gras,
  # puis des lignes. Assez pour exporter un tableau du Guide (Michael
  # 2026-12-17) ou le grand livre (2026-12-22) ; pas de gem, un .xlsx n'est
  # qu'un zip de XML.
  #
  #   Xlsx::Writer.call(sheet: "Passation", header: ["Pôle", "Qui"], rows: [["Ferme", "Mag"]],
  #                     widths: [20, 12], frozen: 2)
  #   Xlsx::Writer.workbook([{ sheet: "Balance", header: [...], rows: [...] }, ...])
  #
  # Un texte reste un texte ; un nombre devient un nombre à deux décimales et
  # une `Date` une vraie date, pour que le tableur sache additionner et trier.
  # À l'impression : A4 en paysage, toutes les colonnes sur la largeur.
  class Writer
    # Une ligne en gras (un total).
    Bold = Struct.new(:values)

    # Les styles de `styles.xml`, dans l'ordre de `cellXfs`.
    HEADER_STYLE = 1
    STYLES = { text: 2, number: 3, date: 4 }.freeze
    BOLD_STYLES = { text: 5, number: 6, date: 7 }.freeze
    EPOCH = Date.new(1899, 12, 30)

    # `widths` en caractères ; `frozen` : colonnes figées à gauche (la ligne
    # des titres l'est toujours) ; `filter` : les filtres d'Excel sur les titres.
    Sheet = Struct.new(:sheet, :header, :rows, :widths, :frozen, :filter, keyword_init: true) do
      def name = sheet.to_s.gsub(%r{[\[\]:*?/\\]}, " ").strip.first(31).presence || "Feuille 1"
    end

    def self.call(**options) = workbook([options])
    def self.workbook(sheets) = new(sheets).to_s

    def initialize(sheets)
      @sheets = sheets.map { |options| Sheet.new(**options) }
    end

    def to_s
      buffer = Zip::OutputStream.write_buffer(StringIO.new) do |zip|
        {
          "[Content_Types].xml" => content_types,
          "_rels/.rels" => root_rels,
          "xl/workbook.xml" => workbook,
          "xl/_rels/workbook.xml.rels" => workbook_rels,
          "xl/styles.xml" => styles,
          **@sheets.each_with_index.to_h { |sheet, index| ["xl/worksheets/sheet#{index + 1}.xml", worksheet(sheet)] }
        }.each do |path, xml|
          zip.put_next_entry(path)
          zip.write(xml)
        end
      end
      buffer.string
    end

    private

    def esc(text) = ERB::Util.html_escape(text.to_s.gsub(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/, ""))

    def each_sheet = @sheets.each_with_index.map { |sheet, index| yield(sheet, index + 1) }.join

    def column_letter(index)
      letters = +""
      index += 1
      while index.positive?
        index, remainder = (index - 1).divmod(26)
        letters.prepend((65 + remainder).chr)
      end
      letters
    end

    def row_xml(row, number, styles)
      styles, row = BOLD_STYLES, row.values if row.is_a?(Bold)
      cells = row.each_with_index.filter_map do |value, index|
        next if value.to_s.empty?

        cell_xml("#{column_letter(index)}#{number}", value, styles)
      end
      %(<row r="#{number}">#{cells.join}</row>)
    end

    def cell_xml(reference, value, styles)
      case value
      when Numeric then %(<c r="#{reference}" s="#{styles[:number]}"><v>#{value}</v></c>)
      when Date then %(<c r="#{reference}" s="#{styles[:date]}"><v>#{(value.to_date - EPOCH).to_i}</v></c>)
      else %(<c r="#{reference}" t="inlineStr" s="#{styles[:text]}"><is><t xml:space="preserve">#{esc(value)}</t></is></c>)
      end
    end

    def worksheet(sheet)
      frozen = sheet.frozen.to_i
      pane = if frozen.positive?
               top_left = "#{column_letter(frozen)}2"
               %(<pane xSplit="#{frozen}" ySplit="1" topLeftCell="#{top_left}" activePane="bottomRight" state="frozen"/>)
             else
               %(<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>)
             end
      cols = Array(sheet.widths).each_with_index.map do |width, index|
        %(<col min="#{index + 1}" max="#{index + 1}" width="#{width.to_i.clamp(6, 80)}" customWidth="1"/>)
      end
      rows = [row_xml(sheet.header, 1, Hash.new(HEADER_STYLE))] +
             sheet.rows.each_with_index.map { |row, index| row_xml(row, index + 2, STYLES) }
      filter = %(<autoFilter ref="A1:#{column_letter(sheet.header.size - 1)}#{sheet.rows.size + 1}"/>) if sheet.filter

      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>
        <sheetViews><sheetView workbookViewId="0">#{pane}</sheetView></sheetViews>
        #{"<cols>#{cols.join}</cols>" if cols.any?}
        <sheetData>#{rows.join}</sheetData>
        #{filter}
        <pageSetup paperSize="9" orientation="landscape" fitToWidth="1" fitToHeight="0"/>
        </worksheet>
      XML
    end

    def content_types
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
        #{each_sheet { |_, number| %(<Override PartName="/xl/worksheets/sheet#{number}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>) }}
        <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
        </Types>
      XML
    end

    def root_rels
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
        </Relationships>
      XML
    end

    def workbook
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <sheets>#{each_sheet { |sheet, number| %(<sheet name="#{esc(sheet.name)}" sheetId="#{number}" r:id="rId#{number}"/>) }}</sheets>
        </workbook>
      XML
    end

    def workbook_rels
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        #{each_sheet { |_, number| %(<Relationship Id="rId#{number}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet#{number}.xml"/>) }}
        <Relationship Id="rId#{@sheets.size + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
        </Relationships>
      XML
    end

    # Style 1 : titres en gras sur fond crème ; 2 à 4 : texte qui revient à la
    # ligne, montant, date ; 5 à 7 : les mêmes en gras.
    def styles
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>
        <fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFFBF9F5"/></patternFill></fill></fills>
        <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
        <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
        <cellXfs count="8"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>
        <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf><xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1"><alignment vertical="top"/></xf><xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1"><alignment vertical="top"/></xf>
        <xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf><xf numFmtId="4" fontId="1" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1"><alignment vertical="top"/></xf><xf numFmtId="14" fontId="1" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1" applyAlignment="1"><alignment vertical="top"/></xf></cellXfs>
        </styleSheet>
      XML
    end
  end
end
