module Word
  # Des paragraphes et des tableaux, en Markdown du Guide (CommonMark, tableaux,
  # cases à cocher). Ce que le texte contient de signes Markdown est échappé.
  class MarkdownWriter
    SPECIAL = /[\\`*\[]|<(?=[a-z!?\/])|&(?=#?\w+;)|~(?=~)|(?<![[:alnum:]])_|_(?![[:alnum:]])/i
    LINE_START = /\A(?:(\#{1,6}|[-+>])(?=\s|\z)|(\d{1,9})([.)])(?=\s|\z)|([-=]{3,}\s*\z))/
    CHECKBOXES = { "☐" => "[ ]", "☑" => "[x]", "☒" => "[x]" }.freeze

    def initialize(document)
      @document = document
      @counters = Hash.new { |all, key| all[key] = {} }
    end

    def to_s
      parts = write(@document.blocks)
      if @document.notes.any?
        parts << "## Notes"
        parts << @document.notes.each_with_index.map { |note, index| "#{index + 1}. #{inline(note.runs, line: ' ')}" }.join("\n")
      end
      "#{parts.join("\n\n")}\n".sub(/\A\n+/, "")
    end

    private

    # Les blocs, une chaîne par élément ; les lignes d'une même liste font un bloc.
    def write(blocks)
      parts = []
      items = nil
      blocks.flat_map { |block| block.is_a?(Paragraph) ? split_boxes(block) : [block] }.each do |block|
        next if block.is_a?(Paragraph) && block.blank?

        line = block.is_a?(Paragraph) && block.heading.nil? ? list_line(block) : nil
        if line
          items ? items << line : parts << (items = [line])
          next
        end
        items = nil
        @indents = nil
        parts << (block.is_a?(Table) ? table(block) : paragraph(block))
      end
      parts.flat_map { |part| part.is_a?(Array) && part.first.is_a?(Array) ? join_items(part) : part }.compact_blank
    end

    # Plusieurs cases dans un même paragraphe, séparées par des retours à la
    # ligne : une ligne de liste chacune.
    def split_boxes(block)
      return [block] unless block.text.match?(/\n\s*[☐☑☒]/)

      block.runs.flat_map { |run| run.text.split(/(?<=\n)/).map { |text| run.dup.tap { |part| part.text = text } } }
           .slice_when { |before, after| before.text.end_with?("\n") && after.text.match?(/\A\s*[☐☑☒]/) }
           .map { |runs| Paragraph.new(runs: runs, heading: block.heading, list: block.list) }
    end

    def join_items(items) = items.map { |indent, text| text.gsub(/^/, " " * indent) }.join("\n")

    def paragraph(block)
      text = inline(block.runs, plain: block.heading.present?, line: block.heading ? " " : "  \n")
      label = literal_label(block.list)
      text = "#{escape(label)} #{text}" if label
      return "#{'#' * block.heading.clamp(1, 6)} #{text}" if block.heading

      protect(text)
    end

    # [retrait, « - texte »], ou `nil` si ce n'est pas une ligne de liste.
    def list_line(block)
      box = CHECKBOXES[block.text.lstrip[0]]
      list = block.list
      return unless box || list&.format
      return if list && !box && literal?(list)

      level = list&.level.to_i
      marker = list&.format == :number ? "#{count(list)}." : "-"
      text = inline(block.runs, line: "  \n")
      text = box ? "#{box} #{text.lstrip[1..].lstrip}" : protect(text)

      # Le retrait d'une ligne suit la largeur du signe des lignes au-dessus.
      @indents = (@indents || []).first(level)
      indent = @indents.sum
      @indents << (marker.length + 1)
      [indent, "#{marker} #{text.gsub("\n", "\n#{' ' * (marker.length + 1)}")}"]
    end

    # « 1.2 » ou « Article 3 » : Markdown ne sait pas numéroter ainsi, le numéro
    # devient du texte.
    def literal?(list) = list.format == :number && !list.label.to_s.match?(/\A\W*%\d\W*\z/)

    def literal_label(list)
      return unless list&.format == :number

      count(list)
      list.label.to_s.gsub(/%(\d)/) { @counters[list.key][Regexp.last_match(1).to_i - 1] || 1 }.strip.presence
    end

    def count(list)
      counters = @counters[list.key]
      counters.delete_if { |level, _| level > list.level }
      counters[list.level] = counters[list.level] ? counters[list.level] + 1 : (list.start || 1)
    end

    def table(block)
      rows = block.rows.reject { |cells| cells.all? { |cell| cell.all? { |inner| inner.is_a?(Paragraph) && inner.blank? } } }
      return if rows.empty?

      width = rows.map(&:size).max
      # Une seule colonne : un cadre autour d'un texte, pas un tableau.
      return write(rows.flatten).join("\n\n") if width == 1

      lines = rows.map do |cells|
        texts = cells.map { |cell| cell_text(cell) }
        "| #{(texts + ([''] * (width - texts.size))).join(' | ')} |"
      end
      lines.insert(1, "|#{' --- |' * width}")
      lines.join("\n")
    end

    def cell_text(blocks)
      blocks.flat_map { |block| block.is_a?(Table) ? block.rows.flatten : block }
            .select { |block| block.is_a?(Paragraph) && !block.blank? }
            .map { |block| inline(block.runs, line: " ").gsub("|", "\\|") }.join(" / ")
    end

    # Les morceaux voisins de même mise en forme sont réunis, et les espaces
    # sortent des étoiles : « ** mot** » ne serait pas du gras.
    def inline(runs, line:, plain: false)
      merged = runs.reject { |run| run.text.empty? }.map(&:dup).each_with_object([]) do |run, all|
        run.bold = run.italic = false if plain
        run.bold = run.italic = run.strike = false if run.text.strip.empty? && !run.href
        same = all.last && %i[bold italic strike href].all? { |key| (all.last[key] || nil) == (run[key] || nil) }
        same ? all.last.text += run.text : all << run
      end
      merged.map { |run| decorate(run) }.join.gsub(/[ \t]*\n[ \t]*/, "\n").strip.gsub(/\n+/, line)
    end

    def decorate(run)
      before, core, after = run.text.match(/\A(\s*)(.*?)(\s*)\z/m).captures
      return run.text if core.empty?

      text = run.href && core == run.href ? core : escape(core)
      # Le gras ne traverse pas un retour à la ligne vide ; un retour simple va.
      text = "~~#{text}~~" if run.strike
      text = "*#{text}*" if run.italic
      text = "**#{text}**" if run.bold
      text = "[#{text}](#{run.href.gsub(' ', '%20').gsub('(', '%28').gsub(')', '%29')})" if run.href && core != run.href
      "#{before}#{text}#{after}"
    end

    def escape(text) = text.gsub(SPECIAL) { |sign| "\\#{sign}" }

    # Un début de paragraphe qui ferait une liste ou un titre sans le vouloir.
    def protect(text)
      text.sub(LINE_START) { Regexp.last_match(2) ? "#{Regexp.last_match(2)}\\#{Regexp.last_match(3)}" : "\\#{Regexp.last_match(0)}" }
    end
  end
end
