require "zip"

module Documents
  module Export
    # Un document Markdown en ODT (OpenOffice, LibreOffice, Word) : de vrais
    # titres, de vraies listes et de vrais tableaux, qui se modifient.
    class Odt
      MIME = "application/vnd.oasis.opendocument.text".freeze
      NAMESPACES = {
        office: "urn:oasis:names:tc:opendocument:xmlns:office:1.0", style: "urn:oasis:names:tc:opendocument:xmlns:style:1.0",
        text: "urn:oasis:names:tc:opendocument:xmlns:text:1.0", table: "urn:oasis:names:tc:opendocument:xmlns:table:1.0",
        fo: "urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0", svg: "urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0",
        draw: "urn:oasis:names:tc:opendocument:xmlns:drawing:1.0", xlink: "http://www.w3.org/1999/xlink", dc: "http://purl.org/dc/elements/1.1/", meta: "urn:oasis:names:tc:opendocument:xmlns:meta:1.0"
      }.map { |name, uri| %(xmlns:#{name}="#{uri}") }.join(" ").freeze
      LEVELS = 8
      STEP = 0.6
      HEADINGS = { 1 => 20, 2 => 16, 3 => 13, 4 => 12, 5 => 11, 6 => 11 }.freeze
      TABLE_STYLES = <<~XML.freeze
        <style:style style:name="Tableau" style:family="table"><style:table-properties style:rel-width="100%" table:align="margins"/></style:style>
        <style:style style:name="Case" style:family="table-cell"><style:table-cell-properties fo:padding="0.12cm" fo:border="0.5pt solid #e4dccb"/></style:style>
        <style:style style:name="CaseEntete" style:family="table-cell"><style:table-cell-properties fo:padding="0.12cm" fo:border="0.5pt solid #e4dccb" fo:background-color="#f7f2e9"/></style:style>
      XML
      private_constant :TABLE_STYLES, :NAMESPACES, :LEVELS, :STEP, :HEADINGS

      def initialize(markdown, title:)
        @blocks = Blocks.read(markdown)
        @title = title
      end

      def render
        # Le type d'abord, sans compression : c'est à lui qu'on reconnaît un ODT.
        Zip::OutputStream.write_buffer(StringIO.new("".b), suppress_extra_fields: true) do |zip|
          zip.put_next_entry("mimetype", nil, nil, Zip::Entry::STORED)
          zip.write MIME
          { "content.xml" => content, "styles.xml" => styles, "meta.xml" => meta, "META-INF/manifest.xml" => manifest }.each do |name, xml|
            zip.put_next_entry(name)
            zip.write %(<?xml version="1.0" encoding="UTF-8"?>\n#{xml})
          end
          @pictures.each do |path, image|
            zip.put_next_entry(path)
            zip.write image.data
          end
        end.string
      end

      private

      def content
        @spans = {}
        @tables = 0
        @pictures = {}
        @table_styles = +""
        body = draw(@blocks)
        <<~XML
          <office:document-content #{NAMESPACES} office:version="1.3">
          <office:automatic-styles>#{span_styles}#{TABLE_STYLES}#{@table_styles}#{list_styles}</office:automatic-styles>
          <office:body><office:text>#{body.presence || '<text:p/>'}</office:text></office:body>
          </office:document-content>
        XML
      end

      def draw(blocks, style: "Texte", level: 0)
        blocks.map do |block|
          case block
          when Blocks::Heading then %(<text:h text:style-name="Titre#{block.level}" text:outline-level="#{block.level}">#{inline(block.runs)}</text:h>)
          when Blocks::Paragraph then paragraph(block.runs, style)
          when Blocks::List then list(block, level + 1)
          when Blocks::Table then table(block)
          when Blocks::Quote then draw(block.blocks, style: "Citation", level: level)
          when Blocks::Code then block.text.lines(chomp: true).map { |line| %(<text:p text:style-name="Code">#{escape(line)}</text:p>) }.join
          when Blocks::Image then image(block)
          when Blocks::Rule then %(<text:p text:style-name="Filet"/>)
          end
        end.join
      end

      def paragraph(runs, style, before: "") = %(<text:p text:style-name="#{style}">#{before}#{inline(runs)}</text:p>)

      # À sa taille d'écran, sans dépasser la largeur de la page.
      def image(block)
        path = "Pictures/image#{@pictures.size + 1}.#{block.type == 'image/png' ? 'png' : 'jpg'}"
        @pictures[path] = block
        scale = [2.54 / 96, 16.5 / block.width, 17.0 / block.height].min
        size = %(svg:width="#{(block.width * scale).round(2)}cm" svg:height="#{(block.height * scale).round(2)}cm")
        %(<text:p text:style-name="Image"><draw:frame draw:name="Image #{@pictures.size}" text:anchor-type="as-char" #{size}>) +
          %(<draw:image xlink:href="#{path}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/><svg:desc>#{ERB::Util.h(block.alt)}</svg:desc></draw:frame></text:p>)
      end

      # Une liste de cases n'a pas de puce : la case est un signe, qu'on peut
      # remplacer par une case cochée.
      def list(block, level)
        style = if block.tasks? then "Cases" else block.ordered ? "Numeros" : "Puces" end
        items = block.items.each_with_index.map do |item, index|
          start = %( text:start-value="#{block.start}") if block.ordered && index.zero? && block.start != 1
          "<text:list-item#{start}>#{item(item, level, block.tasks?)}</text:list-item>"
        end
        %(<text:list text:style-name="#{style}">#{items.join}</text:list>)
      end

      def item(item, level, tasks)
        sign = { true => "☑\u{FE0E}", false => "☐", nil => "•" }[item.checked]
        first, *others = item.blocks
        lead = "#{sign}<text:tab/>" if tasks
        return paragraph([], "Liste", before: lead.to_s) + draw(item.blocks, style: "Liste", level: level) unless first.is_a?(Blocks::Paragraph)

        paragraph(first.runs, "Liste", before: lead.to_s) + (others.any? ? draw(others, style: "Liste", level: level) : "")
      end

      def table(block)
        columns = block.aligns.size
        return "" if columns.zero?

        shared = block.rows.reject { |cells| Blocks::Table.whole?(cells) }
        name = "Tableau#{@tables += 1}"
        weights = Array.new(columns) { |index| Math.sqrt(shared.map { |cells| cells[index].to_a.sum { |run| run.text.length } }.max.to_i + 12) }
        cols = weights.each_with_index.map do |weight, index|
          @table_styles << %(<style:style style:name="#{name}.C#{index}" style:family="table-column"><style:table-column-properties style:rel-column-width="#{(weight * 1000).round}*"/></style:style>)
          %(<table:table-column table:style-name="#{name}.C#{index}"/>)
        end
        head, *rows = block.rows.map.with_index { |cells, index| row(cells, block.aligns, index.zero?) }
        %(<table:table table:name="#{name}" table:style-name="Tableau">#{cols.join}<table:table-header-rows>#{head}</table:table-header-rows>#{rows.join}</table:table><text:p text:style-name="Texte"/>)
      end

      def row(cells, aligns, head)
        if Blocks::Table.whole?(cells)
          span = %(<table:table-cell table:style-name="#{head ? 'CaseEntete' : 'Case'}" table:number-columns-spanned="#{aligns.size}" office:value-type="string">)
          return "<table:table-row>#{span}#{paragraph(cells.first, head ? 'Entete' : 'Cellule')}</table:table-cell>#{'<table:covered-table-cell/>' * (aligns.size - 1)}</table:table-row>"
        end

        inner = aligns.each_with_index.map do |align, index|
          style = "#{head ? 'Entete' : 'Cellule'}#{{ center: 'Centre', right: 'Droite' }[align]}"
          %(<table:table-cell table:style-name="#{head ? 'CaseEntete' : 'Case'}" office:value-type="string">#{paragraph(cells[index].to_a, style)}</table:table-cell>)
        end
        "<table:table-row>#{inner.join}</table:table-row>"
      end

      def inline(runs)
        runs.map do |run|
          text = escape(run.text)
          key = %i[bold italic strike code].select { |name| run[name] }
          text = %(<text:span text:style-name="#{@spans[key] ||= "S#{@spans.size + 1}"}">#{text}</text:span>) if key.any?
          text = %(<text:a xlink:type="simple" xlink:href="#{ERB::Util.h(run.href)}">#{text}</text:a>) if run.href
          text
        end.join
      end

      # Hors des signes que XML refuse ; les espaces répétés et les retours ont leur balise.
      def escape(text)
        ERB::Util.h(text.gsub(/[^\u{9}\u{A}\u{20}-\u{D7FF}\u{E000}-\u{FFFD}\u{10000}-\u{10FFFF}]/, "")).to_str
                 .gsub(/^ | {2,}/) { |spaces| %(<text:s text:c="#{spaces.length}"/>) }.gsub("\t", "<text:tab/>").gsub("\n", "<text:line-break/>")
      end

      SPAN = {
        bold: %(fo:font-weight="bold" style:font-weight-asian="bold" style:font-weight-complex="bold"), italic: %(fo:font-style="italic"),
        strike: %(style:text-line-through-style="solid" style:text-line-through-type="single"), code: %(style:font-name="Code" fo:background-color="#f7f2e9")
      }.freeze
      private_constant :SPAN

      def span_styles
        @spans.map { |keys, name| %(<style:style style:name="#{name}" style:family="text"><style:text-properties #{SPAN.values_at(*keys).join(' ')}/></style:style>) }.join
      end

      def list_styles
        (1..LEVELS).each_with_object("Puces" => +"", "Numeros" => +"", "Cases" => +"") do |level, all|
          all["Puces"] << %(<text:list-level-style-bullet text:level="#{level}" text:bullet-char="#{%w[• ◦ ▪][(level - 1) % 3]}">#{indent(level, 'listtab')}</text:list-level-style-bullet>)
          all["Numeros"] << %(<text:list-level-style-number text:level="#{level}" style:num-format="1" style:num-suffix=".">#{indent(level, 'listtab')}</text:list-level-style-number>)
          all["Cases"] << %(<text:list-level-style-number text:level="#{level}" style:num-format="">#{indent(level, 'nothing')}</text:list-level-style-number>)
        end.map { |name, levels| %(<text:list-style style:name="#{name}">#{levels}</text:list-style>) }.join
      end

      def indent(level, follow)
        left = (STEP * level).round(2)
        tab = %( text:list-tab-stop-position="#{left}cm") if follow == "listtab"
        %(<style:list-level-properties text:list-level-position-and-space-mode="label-alignment"><style:list-level-label-alignment text:label-followed-by="#{follow}"#{tab} fo:text-indent="-#{STEP}cm" fo:margin-left="#{left}cm"/></style:list-level-properties>)
      end

      def styles
        paragraphs = [
          style("Texte", para: 'fo:margin-bottom="0.25cm" fo:line-height="130%"'),
          style("Liste", para: 'fo:margin-bottom="0.1cm" fo:line-height="130%"'),
          style("Citation", para: 'fo:margin-left="0.6cm" fo:margin-bottom="0.25cm" fo:padding-left="0.3cm" fo:border-left="2pt solid #e4dccb"', text: 'fo:color="#5f6b67"'),
          style("Code", para: 'fo:background-color="#f7f2e9"', text: 'style:font-name="Code" fo:font-size="9pt"'),
          style("Image", para: 'fo:margin-bottom="0.25cm"'),
          style("Filet", para: 'fo:margin-bottom="0.35cm" fo:border-bottom="0.75pt solid #e4dccb"'),
          *{ "" => "start", "Centre" => "center", "Droite" => "end" }.flat_map do |suffix, align|
            [style("Cellule#{suffix}", para: %(fo:text-align="#{align}"), text: 'fo:font-size="10pt"'),
             style("Entete#{suffix}", para: %(fo:text-align="#{align}"), text: 'fo:font-size="10pt" fo:font-weight="bold" fo:color="#0b3d3a"')]
          end,
          *HEADINGS.map do |level, size|
            style("Titre#{level}", label: "Heading #{level}", outline: level, para: 'fo:margin-top="0.45cm" fo:margin-bottom="0.2cm" fo:keep-with-next="always"',
                                   text: %(fo:font-size="#{size}pt" fo:font-weight="bold" fo:color="#0b3d3a"))
          end
        ]
        <<~XML
          <office:document-styles #{NAMESPACES} office:version="1.3">
          <office:font-face-decls>
          <style:font-face style:name="Texte" svg:font-family="'Be Vietnam Pro', 'Liberation Sans', Arial" style:font-family-generic="swiss"/>
          <style:font-face style:name="Code" svg:font-family="'DejaVu Sans Mono', 'Liberation Mono', 'Courier New'" style:font-family-generic="modern"/>
          </office:font-face-decls>
          <office:styles>
          <style:default-style style:family="paragraph"><style:paragraph-properties style:tab-stop-distance="1.25cm"/><style:text-properties style:font-name="Texte" fo:font-size="11pt" fo:color="#1f2a28" fo:language="fr" fo:country="BE"/></style:default-style>
          #{paragraphs.join("\n")}
          </office:styles>
          <office:automatic-styles><style:page-layout style:name="A4"><style:page-layout-properties #{page} fo:margin="2cm"/></style:page-layout></office:automatic-styles>
          <office:master-styles><style:master-page style:name="Standard" style:page-layout-name="A4"/></office:master-styles>
          </office:document-styles>
        XML
      end

      # En paysage quand un tableau a beaucoup de colonnes, comme le PDF.
      def page
        wide = @blocks.any? { |block| block.is_a?(Blocks::Table) && block.aligns.size > 7 }
        return 'fo:page-width="29.7cm" fo:page-height="21cm" style:print-orientation="landscape"' if wide

        'fo:page-width="21cm" fo:page-height="29.7cm" style:print-orientation="portrait"'
      end

      def style(name, para: "", text: nil, label: nil, outline: nil)
        %(<style:style style:name="#{name}" style:display-name="#{label || name}" style:family="paragraph"#{%( style:default-outline-level="#{outline}") if outline}>) +
          %(<style:paragraph-properties #{para}/>#{"<style:text-properties #{text}/>" if text}</style:style>)
      end

      def meta
        %(<office:document-meta #{NAMESPACES} office:version="1.3"><office:meta><dc:title>#{escape(@title)}</dc:title><dc:creator>Les 4 Sources</dc:creator><dc:date>#{Time.current.utc.iso8601}</dc:date></office:meta></office:document-meta>)
      end

      def manifest
        files = { "/" => MIME, "content.xml" => "text/xml", "styles.xml" => "text/xml", "meta.xml" => "text/xml", **@pictures.transform_values(&:type) }
        entries = files.map { |path, type| %(<manifest:file-entry manifest:full-path="#{path}" manifest:media-type="#{type}"/>) }
        %(<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">#{entries.join}</manifest:manifest>)
      end
    end
  end
end
