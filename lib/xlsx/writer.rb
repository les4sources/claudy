require "zip"
require "stringio"
require "erb"

module Xlsx
  # Écrit un classeur Excel (.xlsx) d'une seule feuille : une ligne de titres
  # en gras, puis des lignes de texte. Assez pour exporter un tableau du Guide
  # (Michael 2026-12-17) ; pas de gem, un .xlsx n'est qu'un zip de XML.
  #
  #   Xlsx::Writer.call(sheet: "Passation", header: ["Pôle", "Qui"], rows: [["Ferme", "Mag"]],
  #                     widths: [20, 12], frozen: 2)
  class Writer
    def self.call(**options) = new(**options).to_s

    # `widths` en caractères ; `frozen` : colonnes figées à gauche (la ligne
    # des titres l'est toujours).
    def initialize(sheet:, header:, rows:, widths: [], frozen: 0)
      @sheet = sheet.to_s.gsub(%r{[\[\]:*?/\\]}, " ").strip.first(31).presence || "Feuille 1"
      @header = header
      @rows = rows
      @widths = widths
      @frozen = frozen.to_i
    end

    def to_s
      buffer = Zip::OutputStream.write_buffer(StringIO.new) do |zip|
        {
          "[Content_Types].xml" => content_types,
          "_rels/.rels" => root_rels,
          "xl/workbook.xml" => workbook,
          "xl/_rels/workbook.xml.rels" => workbook_rels,
          "xl/styles.xml" => styles,
          "xl/worksheets/sheet1.xml" => worksheet
        }.each do |path, xml|
          zip.put_next_entry(path)
          zip.write(xml)
        end
      end
      buffer.string
    end

    private

    def esc(text) = ERB::Util.html_escape(text.to_s.gsub(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/, ""))

    def column_letter(index)
      letters = +""
      index += 1
      while index.positive?
        index, remainder = (index - 1).divmod(26)
        letters.prepend((65 + remainder).chr)
      end
      letters
    end

    def row_xml(values, number, style)
      cells = values.each_with_index.filter_map do |value, index|
        next if value.to_s.empty?

        %(<c r="#{column_letter(index)}#{number}" t="inlineStr"#{%( s="#{style}") if style}><is><t xml:space="preserve">#{esc(value)}</t></is></c>)
      end
      %(<row r="#{number}">#{cells.join}</row>)
    end

    def worksheet
      pane = if @frozen.positive?
               top_left = "#{column_letter(@frozen)}2"
               %(<pane xSplit="#{@frozen}" ySplit="1" topLeftCell="#{top_left}" activePane="bottomRight" state="frozen"/>)
             else
               %(<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>)
             end
      cols = @widths.each_with_index.map do |width, index|
        %(<col min="#{index + 1}" max="#{index + 1}" width="#{width.to_i.clamp(6, 80)}" customWidth="1"/>)
      end
      rows = [row_xml(@header, 1, 1)] + @rows.each_with_index.map { |values, index| row_xml(values, index + 2, 2) }

      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <sheetViews><sheetView workbookViewId="0">#{pane}</sheetView></sheetViews>
        #{"<cols>#{cols.join}</cols>" if cols.any?}
        <sheetData>#{rows.join}</sheetData>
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
        <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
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
        <sheets><sheet name="#{esc(@sheet)}" sheetId="1" r:id="rId1"/></sheets>
        </workbook>
      XML
    end

    def workbook_rels
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
        <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
        </Relationships>
      XML
    end

    # Style 1 : titres en gras sur fond crème ; style 2 : texte qui revient à la ligne.
    def styles
      <<~XML
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
        <fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>
        <fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFFBF9F5"/></patternFill></fill></fills>
        <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
        <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
        <cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf></cellXfs>
        </styleSheet>
      XML
    end
  end
end
