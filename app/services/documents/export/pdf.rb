require "prawn"
require "prawn/table"

module Documents
  module Export
    # Un document Markdown en PDF, à la charte des 4 Sources (mêmes polices que
    # les devis). En paysage quand un tableau a trop de colonnes.
    class Pdf
      INK = "1F2A28"
      FOREST = "0B3D3A"
      SOFT = "5F6B67"
      LINE = "E4DCCB"
      SAND = "F7F2E9"
      LINK = "1C6B72"
      ASSETS = Rails.root.join("lib/pdf_assets")
      SIZE = 10
      HEADINGS = { 1 => 20, 2 => 15, 3 => 12.5, 4 => 11, 5 => 10.5, 6 => 10 }.freeze
      GAP = 7
      INDENT = 16
      WIDE = 7
      private_constant :INK, :FOREST, :SOFT, :LINE, :SAND, :LINK, :ASSETS, :SIZE, :HEADINGS, :GAP, :INDENT, :WIDE

      def initialize(markdown, title:)
        @blocks = Blocks.read(markdown)
        @title = title
      end

      def render
        wide = @blocks.any? { |block| block.is_a?(Blocks::Table) && block.aligns.size > WIDE }
        @pdf = Prawn::Document.new(page_size: "A4", page_layout: wide ? :landscape : :portrait, margin: [52, 56, 60, 56],
                                   info: { Title: @title, Author: "Les 4 Sources", CreationDate: Time.current.to_time })
        fonts
        draw(@blocks)
        footer
        @pdf.render
      end

      private

      def fonts
        signs = ASSETS.join("dejavu-sans-signes.ttf").to_s
        mono = ASSETS.join("dejavu-sans-mono.ttf").to_s
        @pdf.font_families.update(
          "Texte" => { normal: "regular", bold: "semibold", italic: "italic", bold_italic: "semibold-italic" }
                       .transform_values { |name| ASSETS.join("be-vietnam-pro-#{name}.ttf").to_s },
          "Titre" => %i[normal bold italic bold_italic].index_with { ASSETS.join("fraunces-semibold.ttf").to_s },
          "Signes" => %i[normal bold italic bold_italic].index_with { signs },
          "Code" => %i[normal bold italic bold_italic].index_with { mono }
        )
        @pdf.font "Texte", size: SIZE
        # Les flèches et les coches que la police de la charte n'a pas.
        @pdf.fallback_fonts ["Signes"]
        @pdf.default_leading 3
        @pdf.fill_color INK
        @pdf.stroke_color LINE
      end

      def draw(blocks)
        blocks.each_with_index do |block, index|
          @pdf.move_down gap(blocks[index - 1], block) if index.positive?
          case block
          when Blocks::Heading then heading(block)
          when Blocks::Paragraph then text(block.runs)
          when Blocks::List then list(block)
          when Blocks::Table then table(block)
          when Blocks::Quote then quote(block)
          when Blocks::Code then code(block)
          when Blocks::Image then image(block)
          when Blocks::Rule then @pdf.stroke_horizontal_rule
          end
        end
      end

      def gap(before, block)
        return 12 if block.is_a?(Blocks::Heading) && !before.is_a?(Blocks::Heading)

        before.is_a?(Blocks::Heading) ? 4 : GAP
      end

      # Un titre ne reste jamais seul au bas d'une page.
      def heading(block)
        size = HEADINGS.fetch(block.level)
        @pdf.start_new_page if @pdf.cursor < (size * 1.5) + 40
        @pdf.font(block.level <= 2 ? "Titre" : "Texte") do
          @pdf.formatted_text fragments(block.runs.map { |run| run.dup.tap { |copy| copy.bold = block.level > 2 } }, color: FOREST), size: size, leading: 1
        end
      end

      def text(runs, **) = @pdf.formatted_text(fragments(runs), **)

      # À sa taille d'écran, sans dépasser la largeur ni les deux tiers d'une page.
      def image(block)
        scale = [0.75, @pdf.bounds.width / block.width, @pdf.margin_box.height * 0.66 / block.height].min
        height = block.height * scale
        @pdf.start_new_page if @pdf.cursor < height
        @pdf.image StringIO.new(block.data), width: block.width * scale, height: height
      rescue Prawn::Errors::UnsupportedImageType
        text([Blocks::Run.new(text: "[Image : #{block.alt}]", italic: true)])
      end

      def list(block)
        block.items.each_with_index do |item, index|
          @pdf.move_down 3 if index.positive?
          @pdf.start_new_page if @pdf.cursor < SIZE * 2
          number = "#{block.start + index}." if block.ordered && item.checked.nil?
          shift = number ? [INDENT, @pdf.width_of(number) + 5].max : INDENT
          mark(item, number)
          @pdf.indent(shift) { item.blocks.empty? ? text([Blocks::Run.new(text: "\u00a0")]) : tight(item.blocks) }
        end
      end

      # Dans une ligne de liste, la sous-liste suit de près.
      def tight(blocks)
        blocks.each_with_index do |block, index|
          @pdf.move_down 3 if index.positive?
          draw([block])
        end
      end

      def mark(item, number)
        top = @pdf.cursor
        return @pdf.draw_text(number, at: [0, top - @pdf.font.ascender], size: SIZE) if number
        return @pdf.fill_circle([4, top - 7.5], 1.9) if item.checked.nil?

        @pdf.save_graphics_state do
          @pdf.stroke_color SOFT
          @pdf.line_width 0.9
          @pdf.stroke_rounded_rectangle [0.5, top - 2.5], 9, 9, 1.5
          next unless item.checked

          @pdf.stroke_color FOREST
          @pdf.line_width 1.4
          @pdf.stroke { @pdf.move_to(2.5, top - 7); @pdf.line_to(4.4, top - 9.1); @pdf.line_to(7.8, top - 4.7) }
        end
      end

      def table(block)
        columns = block.aligns.size
        return if columns.zero?

        size = columns > 5 ? 8 : 9
        rows = split_tall(block.rows, columns).map do |cells|
          whole = Blocks::Table.whole?(cells)
          whole ? [{ content: cell(cells.first), colspan: columns, align: :left }] : cells.map { |runs| cell(runs) }
        end
        @pdf.table(rows, header: true, column_widths: widths(block.rows, columns, size), width: @pdf.bounds.width) do |table|
          table.cells.style(inline_format: true, size: size, leading: 1.5, padding: [5, 6, 6, 6], borders: [:bottom], border_color: LINE, border_width: 0.75)
          table.row(0).style(background_color: SAND, text_color: FOREST, font_style: :bold)
          block.aligns.each_with_index { |align, index| table.columns(index).align = align unless align == :left }
        end
      end

      # La largeur suit la longueur des textes, avec de quoi loger le plus long mot.
      def widths(rows, columns, size)
        available = @pdf.bounds.width
        shared = rows.reject { |cells| Blocks::Table.whole?(cells) }
        texts = Array.new(columns) { |index| shared.map { |cells| cells[index].to_a.map(&:text).join } }
        floors = texts.map { |column| [(column.flat_map(&:split).map(&:length).max.to_i * size * 0.62) + 13, available / columns].min }
        weights = texts.map { |column| Math.sqrt(column.map(&:length).max.to_i + 1) }
        spare = available - floors.sum
        result = floors.zip(weights).map { |floor, weight| (floor + (spare * weight / weights.sum)).floor(2) }
        result[-1] += available - result.sum
        result
      end

      # Une ligne de tableau ne se coupe pas entre deux pages : un texte trop
      # long pour une page se poursuit sur la ligne suivante.
      def split_tall(rows, columns)
        rows.flat_map do |cells|
          shares = Blocks::Table.whole?(cells) ? 1 : columns
          limit = (6000 / shares).clamp(500, 2500)
          parts = cells.map { |runs| cut(runs, limit) }
          Array.new([parts.map(&:size).max, 1].max) { |index| parts.map { |part| part[index] || [] } }
        end
      end

      def cut(runs, limit)
        runs.flat_map { |run| run.text.scan(/.{1,#{limit}}(?:\s|\z)|.{1,#{limit}}/m).map { |text| run.dup.tap { |part| part.text = text } } }
            .each_with_object([]) do |run, parts|
          full = parts.empty? || parts.last.sum { |part| part.text.length } + run.text.length > limit
          full ? parts << [run] : parts.last << run
        end
      end

      def cell(runs)
        runs.map do |run|
          text = clean(run.text).gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
          text = "<b>#{text}</b>" if run.bold
          text = "<i>#{text}</i>" if run.italic
          text = "<strikethrough>#{text}</strikethrough>" if run.strike
          text = "<font name='Code'>#{text}</font>" if run.code
          text = "<link href='#{ERB::Util.h(run.href)}'><color rgb='#{LINK}'><u>#{text}</u></color></link>" if run.href
          text
        end.join
      end

      # Le filet à gauche se trace page par page.
      def quote(block)
        first = @pdf.page_number
        top = @pdf.cursor
        @pdf.indent(14) { draw(block.blocks) }
        last = @pdf.page_number
        bottom = @pdf.cursor
        (first..last).each do |page|
          @pdf.go_to_page(page)
          from = page == first ? top : @pdf.bounds.top
          to = page == last ? bottom : @pdf.bounds.bottom
          @pdf.save_graphics_state do
            @pdf.line_width 2
            @pdf.stroke_vertical_line from, to, at: 3
          end
        end
        @pdf.move_cursor_to bottom
      end

      def code(block)
        lines = block.text.lines(chomp: true).map { |line| [clean(line).gsub(/\A +/) { |spaces| "\u00a0" * spaces.length }.presence || "\u00a0"] }
        return if lines.empty?

        @pdf.table(lines, width: @pdf.bounds.width) do |table|
          table.cells.style(font: "Code", size: 8.5, borders: [], background_color: SAND, padding: [2, 10, 2, 10])
        end
      end

      def fragments(runs, color: nil)
        runs.map do |run|
          styles = [(:bold if run.bold), (:italic if run.italic), (:strikethrough if run.strike), (:underline if run.href)].compact
          { text: clean(run.text), styles: styles, link: run.href, color: run.href ? LINK : (color || (INK if run.strike)), font: ("Code" if run.code) }.compact
        end
      end

      # Un émoji n'existe dans aucune des polices : il ferait un carré vide.
      def clean(text)
        text.each_char.select { |char| char == "\n" || drawable?(char.ord) }.join
      end

      def drawable?(code)
        @drawable ||= Hash.new do |known, char|
          known[char] = char >= 32 && %w[regular signes].any? { |name| glyphs(name)[char].to_i.positive? }
        end
        @drawable[code]
      end

      def glyphs(name)
        @glyphs ||= {}
        @glyphs[name] ||= TTFunk::File.open(ASSETS.join(name == "regular" ? "be-vietnam-pro-regular.ttf" : "dejavu-sans-signes.ttf")).cmap.unicode.first
      end

      def footer
        options = { at: [0, -22], width: @pdf.bounds.width, size: 8, color: SOFT }
        @pdf.number_pages clean(@title).truncate(90), options.merge(align: :left)
        @pdf.number_pages "<page> / <total>", options.merge(align: :right) if @pdf.page_count > 1
      end
    end
  end
end
