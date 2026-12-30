module Word
  # Un .doc (Word 97 à 2003), d'après la description publique du format par
  # Microsoft ([MS-DOC]). Le texte est découpé en morceaux (`pieces`) ; les
  # mises en forme sont rangées à part, par position dans le fichier, dans des
  # pages de 512 octets : une pour les paragraphes, une pour les caractères.
  class DocReader
    # Où trouver chaque table : [position, longueur] dans l'en-tête du fichier.
    STYLES = 0xA2
    CHARACTERS = 0xFA
    PARAGRAPHS = 0x102
    PIECES = 0x1A2
    LISTS = 0x2E2
    LIST_USES = 0x2EA

    # Les propriétés (« sprm ») qui nous servent.
    PROPERTIES = {
      0x0835 => :bold, 0x0836 => :italic, 0x0837 => :strike, 0x083C => :hidden,
      0x2416 => :in_table, 0x2417 => :row_end, 0x260A => :level, 0x460B => :list, 0x2640 => :outline
    }.freeze
    OPERAND_SIZES = { 0 => 1, 1 => 1, 2 => 2, 3 => 4, 4 => 2, 5 => 2, 7 => 3 }.freeze

    TITLE = 62
    CONTENTS = (19..27)
    MARKS = /[\r\a\f]/

    def initialize(content)
      ole = OleFile.new(content)
      @main = ole.stream("WordDocument")
      raise ReadError, "ce n’est pas un document Word lisible" unless @main && u16(@main, 0) == 0xA5EC
      raise ReadError, "il date d’avant Word 97 : ouvre-le dans Word ou LibreOffice et enregistre-le en DOCX" if u16(@main, 2) < 0xC1

      flags = u16(@main, 0x0A)
      raise ReadError, "il est protégé par un mot de passe" if flags.anybits?(0x0100)

      @table = ole.stream(flags.anybits?(0x0200) ? "1Table" : "0Table") or raise ReadError, "le fichier est abîmé"
      @images = 0
    end

    def document
      load_pieces
      @styles = read_styles
      @lists = read_lists
      @paragraph_props = read_pages(PARAGRAPHS, :paragraph)
      @character_props = read_pages(CHARACTERS, :character)

      body = u32(@main, 0x4C)
      notes = body + u32(@main, 0x50)
      blocks = blocks(paragraphs(0, body))
      Document.new(blocks: blocks, notes: footnotes(body, notes), images: @images)
    end

    private

    def u8(data, at) = data.getbyte(at) || 0

    def u16(data, at) = data.byteslice(at, 2).to_s.unpack1("v") || 0

    def u32(data, at) = data.byteslice(at, 4).to_s.unpack1("V") || 0

    def table(position) = @table.byteslice(u32(@main, position), u32(@main, position + 4)).to_s

    # Une table « plc » : n+1 positions, puis n données de taille fixe.
    def plc(data, size)
      count = (data.bytesize - 4) / (4 + size)
      return [] if count < 1

      starts = data.unpack("V#{count + 1}")
      Array.new(count) { |index| [starts[index], starts[index + 1], data.byteslice(((count + 1) * 4) + (index * size), size)] }
    end

    # Le texte entier, et pour chaque morceau où il se trouve dans le fichier.
    def load_pieces
      data = table(PIECES)
      at = 0
      at += 3 + u16(data, at + 1) while u8(data, at) == 1
      raise ReadError, "le fichier est abîmé" unless u8(data, at) == 2

      @text = +""
      @pieces = plc(data.byteslice(at + 5, u32(data, at + 1)).to_s, 8).map do |from, to, info|
        address = u32(info, 2)
        narrow = address.anybits?(0x40000000)
        offset = narrow ? (address & 0x3FFFFFFF) / 2 : address
        width = narrow ? 1 : 2
        raw = @main.byteslice(offset, (to - from) * width).to_s
        # Un caractère par position, même pour un signe illisible.
        chunk = narrow ? raw.bytes.map { |byte| cp1252(byte) }.pack("U*") : raw.unpack("v*").map { |unit| unit.between?(0xD800, 0xDFFF) ? 0xFFFD : unit }.pack("U*")
        @text << chunk.ljust(to - from, " ")
        { from: from, to: to, offset: offset, width: width }
      end
    end

    CP1252 = (0x80..0x9F).to_h { |byte| [byte, [byte].pack("C").force_encoding("Windows-1252").encode("UTF-8", undef: :replace, replace: "?").ord] }.freeze

    def cp1252(byte) = CP1252.fetch(byte, byte)

    # Les propriétés de tout le document, en intervalles de positions du FICHIER.
    def read_pages(position, kind)
      ranges = plc(table(position), 4).flat_map do |_, _, number|
        page = @main.byteslice((u32(number, 0) & 0x3FFFFF) * 512, 512).to_s
        next [] if page.bytesize < 512

        count = u8(page, 511)
        size = kind == :paragraph ? 13 : 1
        Array.new(count) do |index|
          at = u8(page, ((count + 1) * 4) + (index * size)) * 2
          [u32(page, index * 4), u32(page, (index + 1) * 4), kind == :paragraph ? paragraph_props(page, at) : character_props(page, at)]
        end
      end
      ranges.sort_by(&:first)
    end

    def paragraph_props(page, at)
      return { style: 0 } if at.zero?

      size = u8(page, at)
      size, at = size.zero? ? [u8(page, at + 1) * 2, at + 2] : [(size * 2) - 1, at + 1]
      { style: u16(page, at) }.merge(properties(page.byteslice(at + 2, size - 2)))
    end

    def character_props(page, at) = at.zero? ? {} : properties(page.byteslice(at + 1, u8(page, at)))

    def properties(data)
      found = {}
      data = data.to_s
      at = 0
      while at + 2 < data.bytesize
        code = u16(data, at)
        at += 2
        size = OPERAND_SIZES[code >> 13]
        if size.nil?
          # Longueur variable, écrite devant ; sur deux octets pour un tableau.
          size, at = code == 0xD608 ? [u16(data, at) - 1, at + 2] : [u8(data, at), at + 1]
          return found if code == 0xC615 && size == 255
        end
        name = PROPERTIES[code]
        found[name] = size == 2 ? u16(data, at) : u8(data, at) if name
        at += size
      end
      found
    end

    def find(ranges, position)
      index = ranges.bsearch_index { |range| range[1] > position }
      index && ranges[index][0] <= position ? ranges[index][2] : {}
    end

    # Les styles : leur sens (titre 1 à 9…), celui dont ils héritent, leur liste.
    def read_styles
      data = table(STYLES)
      at = 2 + u16(data, 0)
      base = u16(data, 4)
      Array.new(u16(data, 2)) do
        size = u16(data, at)
        style = data.byteslice(at + 2, size).to_s
        at += 2 + size + (size % 2)
        next if size.zero?

        name = base + 2 + (u16(style, base) * 2) + 2
        props = u16(style, 2) & 0xF == 1 ? properties(style.byteslice(name + 4, u16(style, name) - 2)) : {}
        { kind: u16(style, 0) & 0xFFF, parent: u16(style, 2) >> 4, props: props }
      end
    end

    def chain(index)
      found = []
      while (style = @styles[index]) && found.exclude?(style)
        found << style
        index = style[:parent]
      end
      found
    end

    # Le numéro de liste d'un paragraphe mène à un modèle, et lui à ses niveaux.
    def read_lists
      start = u32(@main, LISTS)
      size = u32(@main, LISTS + 4)
      return [] if size.zero?

      at = start + size
      models = Array.new(u16(@table, start)) do |index|
        entry = @table.byteslice(start + 2 + (index * 28), 28).to_s
        levels = Array.new(u8(entry, 26).anybits?(1) ? 1 : 9) do
          level, at = read_level(at)
          level
        end
        [u32(entry, 0), levels]
      end.to_h
      uses = table(LIST_USES)
      Array.new(u32(uses, 0).clamp(0, 10_000)) { |index| models[u32(uses, 4 + (index * 16))] }
    end

    def read_level(at)
      format = u8(@table, at + 4)
      text = at + 28 + u8(@table, at + 24) + u8(@table, at + 25)
      length = u16(@table, text)
      label = @table.byteslice(text + 2, length * 2).to_s.unpack("v*").map { |unit| unit < 9 ? "%#{unit + 1}" : [unit].pack("U") }.join
      [{ format: { 23 => :bullet, 255 => nil }.fetch(format, :number), label: label, start: u32(@table, at) }, text + 2 + (length * 2)]
    end

    # Les paragraphes entre deux positions : { props, paragraph, mark }.
    def paragraphs(from, to)
      fields = []
      found = []
      while from < to
        finish = @text.index(MARKS, from)
        finish = to - 1 if finish.nil? || finish >= to
        props = find(@paragraph_props, file_position(finish))
        styles = chain(props[:style].to_i)
        kinds = styles.pluck(:kind)
        props = styles.reverse.reduce({}) { |all, style| all.merge(style[:props]) }.merge(props)
        runs = runs(from, finish, fields)
        unless CONTENTS.cover?(kinds.first)
          found << { props: props, mark: @text[finish], paragraph: Paragraph.new(runs: runs, heading: heading(props, kinds), list: list(props)) }
        end
        from = finish + 1
      end
      found
    end

    def heading(props, kinds)
      return props[:outline] < 9 ? (props[:outline] + 1).clamp(1, 6) : nil if props[:outline]

      level = kinds.find { |kind| kind.between?(1, 9) }
      level ? level.clamp(1, 6) : (1 if kinds.include?(TITLE))
    end

    def list(props)
      number = props[:list].to_i
      level = props[:level].to_i
      rule = @lists[number - 1]&.at(level) if number.positive?
      List.new(key: number, level: level, **rule) if rule
    end

    def file_position(position)
      piece = @pieces.bsearch { |candidate| candidate[:to] > position }
      piece ? piece[:offset] + ((position - piece[:from]) * piece[:width]) : 0
    end

    def runs(from, to, fields)
      found = []
      while from < to
        piece = @pieces.bsearch { |candidate| candidate[:to] > from } or break
        place = file_position(from)
        index = @character_props.bsearch_index { |range| range[1] > place }
        range = index && @character_props[index]
        props = range && range[0] <= place ? range[2] : {}
        reach = range ? ((range[0] <= place ? range[1] : range[0]) - place + piece[:width] - 1) / piece[:width] : to - from
        finish = [to, piece[:to], from + [reach, 1].max].min
        found.concat(pieces_of_text(@text[from...finish], props, fields))
        from = finish
      end
      found
    end

    # Le texte d'un intervalle, sans ses signes de service : champs, images…
    def pieces_of_text(text, props, fields)
      text.split(/([\x13\x14\x15])/).filter_map do |part|
        case part
        when "\x13" then fields << { instruction: +"", result: false }
        when "\x14" then fields.last&.store(:result, true)
        when "\x15" then fields.pop
        else
          pending = fields.find { |field| !field[:result] }
          next pending[:instruction] << part && nil if pending
          next if part.empty? || props[:hidden].to_i.odd?

          Run.new(text: clean(part), bold: props[:bold].to_i.odd?, italic: props[:italic].to_i.odd?, strike: props[:strike].to_i.odd?,
                  href: fields.filter_map { |field| field[:instruction][HYPERLINK, 1] }.last&.then { |url| url if url.match?(%r{\A(https?://|mailto:)}i) })
        end.then { |run| run if run.is_a?(Run) }
      end
    end

    def clean(text)
      @images += text.count("\x01")
      Word.signs(text).tr("\v\t\x1E", "\n -").gsub("\x02") { " (note #{@note = @note.to_i + 1})" }.gsub(/[\x00-\x08\x0E-\x1F]/, "")
    end

    # Une cellule se ferme par `\a`, une ligne par un `\a` marqué « fin de ligne ».
    def blocks(lines)
      found = []
      rows = nil
      cells = []
      cell = []
      lines.each do |line|
        unless line[:props][:in_table].to_i.odd?
          found << Table.new(rows: rows) if rows&.any?
          rows = nil
          found << line[:paragraph]
          next
        end

        rows ||= []
        if line[:props][:row_end].to_i.odd?
          rows << cells
          cells = []
          cell = []
          next
        end
        cell << line[:paragraph]
        next unless line[:mark] == "\a"

        cells << cell
        cell = []
      end
      found << Table.new(rows: rows) if rows&.any?
      found
    end

    # Le texte des notes suit celui du corps ; chacune commence par son renvoi.
    def footnotes(from, to)
      return [] if to <= from

      @note = nil
      paragraphs(from, to).pluck(:paragraph).slice_before { |paragraph| paragraph.text.match?(/\A\s*\(note \d+\)/) }.filter_map do |group|
        runs = group.flat_map { |paragraph| [*paragraph.runs, Run.new(text: " ")] }
        runs.first.text = runs.first.text.sub(/\A\s*\(note \d+\)\s*/, "") if runs.first
        note = Paragraph.new(runs: runs)
        note unless note.blank?
      end
    end
  end
end
