require "zip"
require "nokogiri"
require "stringio"

module Word
  # Un .docx : une archive de XML. On lit le corps, les styles (pour les
  # titres), la numérotation (pour les listes), les liens et les notes. Les
  # suppressions suivies sont écartées, les ajouts gardés : le texte tel qu'il
  # se lit. En-têtes, pieds de page et table des matières ne sont pas repris.
  class DocxReader
    W = "http://schemas.openxmlformats.org/wordprocessingml/2006/main".freeze
    R = "http://schemas.openxmlformats.org/officeDocument/2006/relationships".freeze
    MAX_ENTRY_BYTES = 50 * 1024 * 1024
    MAX_DEPTH = 40

    # Ce qui enveloppe du texte sans rien y changer.
    WRAPPERS = %w[ins moveTo smartTag sdt sdtContent customXml fldSimple dir bdo].freeze

    def initialize(content)
      @content = content
      @images = 0
      @note_ids = []
      @fields = []
    end

    def document
      Zip::File.open_buffer(StringIO.new(@content)) do |zip|
        @zip = zip
        body = xml("word/document.xml")&.at_xpath("//*[local-name()='body']") or raise ReadError, "ce n’est pas un document Word lisible"
        @links = relationships
        load_styles
        load_numbering
        @blocks = blocks(body)
        @notes = read_notes
      end
      Document.new(blocks: @blocks, notes: @notes, images: @images)
    rescue Zip::Error, Zlib::Error
      raise ReadError, "le fichier est abîmé"
    end

    private

    def xml(path)
      entry = @zip.find_entry(path) or return
      raise ReadError, "le document est anormalement gros" if entry.size > MAX_ENTRY_BYTES

      Nokogiri::XML(entry.get_input_stream.read)
    end

    def val(node, name = "val") = node&.attribute_with_ns(name, W)&.value

    def child(node, name) = node&.element_children&.find { |element| element.name == name }

    # Une propriété à deux états : présente sans valeur = oui.
    def on?(node) = !node.nil? && !%w[0 false off none].include?(val(node).to_s)

    def relationships
      doc = xml("word/_rels/document.xml.rels") or return {}
      doc.root.element_children.select { |link| link["TargetMode"] == "External" }.to_h { |link| [link["Id"], link["Target"]] }
    end

    def load_styles
      @styles = {}
      xml("word/styles.xml")&.xpath("//w:style", w: W)&.each do |style|
        @styles[val(style, "styleId")] = {
          name: val(child(style, "name")).to_s.downcase, based_on: val(child(style, "basedOn")),
          ppr: child(style, "pPr"), rpr: child(style, "rPr")
        }
      end
    end

    # Le style et ceux dont il hérite, du plus proche au plus lointain.
    def chain(id)
      found = []
      while (style = @styles[id]) && found.exclude?(style)
        found << style
        id = style[:based_on]
      end
      found
    end

    def load_numbering
      @numbering = {}
      doc = xml("word/numbering.xml") or return
      abstracts = doc.xpath("//w:abstractNum", w: W).to_h do |abstract|
        [val(abstract, "abstractNumId"), abstract.xpath("w:lvl", w: W).to_h { |level| [val(level, "ilvl").to_i, level] }]
      end
      doc.xpath("//w:num", w: W).each do |num|
        levels = (abstracts[val(child(num, "abstractNumId"))] || {}).dup
        num.xpath("w:lvlOverride/w:lvl", w: W).each { |level| levels[val(level, "ilvl").to_i] = level }
        @numbering[val(num, "numId")] = levels
      end
    end

    def blocks(node, depth = 0)
      return [] if depth > MAX_DEPTH

      node.element_children.flat_map do |element|
        case element.name
        when "p" then paragraph(element, depth)
        when "tbl" then [table(element, depth)]
        when "sdt" then contents?(element) ? [] : blocks(element, depth + 1)
        when "sdtContent", "customXml", "ins", "moveTo" then blocks(element, depth + 1)
        else []
        end
      end
    end

    def contents?(sdt) = val(sdt.at_xpath("w:sdtPr/w:docPartObj/w:docPartGallery", w: W)).to_s.include?("Table of Contents")

    # Le paragraphe, suivi du texte des zones de texte qui y sont ancrées.
    def paragraph(node, depth)
      props = child(node, "pPr")
      styles = chain(val(child(props, "pStyle")) || @styles.find { |_, style| style[:name] == "normal" }&.first)
      return [] if styles.first && styles.first[:name].match?(/\A(toc \d|table of figures)/)

      boxes = []
      runs = runs(node, boxes: boxes)
      [Paragraph.new(runs: runs, heading: heading(props, styles), list: list(props, styles)), *boxes.flat_map { |box| blocks(box, depth + 1) }]
    end

    def heading(props, styles)
      outline = [props, *styles.pluck(:ppr)].filter_map { |ppr| val(child(ppr, "outlineLvl")) }.first
      return outline.to_i < 9 ? (outline.to_i + 1).clamp(1, 6) : nil if outline
      return 1 if styles.any? { |style| style[:name] == "title" }

      styles.filter_map { |style| style[:name][/\Aheading (\d)/, 1] }.first&.to_i&.clamp(1, 6)
    end

    def list(props, styles)
      sources = [props, *styles.pluck(:ppr)].filter_map { |ppr| child(ppr, "numPr") }
      id = sources.filter_map { |num| val(child(num, "numId")) }.first
      return if id.nil? || id == "0"

      level = sources.filter_map { |num| val(child(num, "ilvl")) }.first.to_i
      rule = @numbering.dig(id, level) or return
      # « Liste à puces 2 » : une liste à part, que son style met en retrait.
      level = [level, styles.first&.dig(:name).to_s[/\Alist (?:bullet|number) (\d)/, 1].to_i - 1].max
      format = { "bullet" => :bullet, "none" => nil }.fetch(val(child(rule, "numFmt")), :number)
      List.new(key: id, level: level, format: format, label: val(child(rule, "lvlText")), start: val(child(rule, "start"))&.to_i)
    end

    def runs(node, href: nil, boxes: [], depth: 0)
      return [] if depth > MAX_DEPTH

      node.element_children.flat_map do |element|
        case element.name
        when "r" then run(element, href, boxes)
        when "hyperlink" then runs(element, href: link(@links[element.attribute_with_ns("id", R)&.value]) || href, boxes: boxes, depth: depth + 1)
        when *WRAPPERS then runs(element, href: href, boxes: boxes, depth: depth + 1)
        else []
        end
      end
    end

    def link(address) = address.to_s.match?(%r{\A(https?://|mailto:)}i) ? address : nil

    def run(node, href, boxes)
      props = child(node, "rPr")
      return [] if on?(child(props, "vanish"))

      text = +""
      node.element_children.each { |element| text << piece(element, boxes) }
      return [] if text.empty? || in_instruction?

      styles = chain(val(child(props, "rStyle"))).pluck(:rpr)
      [Run.new(text: text, bold: flag("b", props, styles), italic: flag("i", props, styles), strike: flag("strike", props, styles),
               href: href || link(@fields.filter_map { |field| field[:instruction][HYPERLINK, 1] }.last))]
    end

    def flag(name, props, styles)
      node = [props, *styles].filter_map { |rpr| child(rpr, name) }.first
      on?(node)
    end

    def in_instruction? = @fields.any? { |field| !field[:result] }

    def piece(element, boxes)
      case element.name
      when "t" then in_instruction? ? "" : Word.signs(element.text)
      when "sym" then in_instruction? ? "" : Word.signs([val(element, "char").to_s.hex].pack("U"))
      when "tab", "ptab" then " "
      when "br", "cr" then "\n"
      when "noBreakHyphen" then "-"
      when "instrText" then @fields.last&.dig(:instruction)&.<<(element.text) && ""
      when "fldChar" then field(val(element, "fldCharType"))
      when "footnoteReference", "endnoteReference" then note(element)
      when "drawing", "pict", "object" then drawing(element, boxes)
      # Word garde une forme pour les vieilles versions : on n'en lit qu'une.
      when "AlternateContent" then (child(element, "Choice") || element).element_children.map { |inner| piece(inner, boxes) }.join
      else ""
      end || ""
    end

    def field(type)
      case type
      when "begin" then @fields << { instruction: +"", result: false }
      when "separate" then @fields.last&.store(:result, true)
      when "end" then @fields.pop
      end
      ""
    end

    def note(element)
      @note_ids << [element.name.delete_suffix("Reference"), val(element, "id")]
      " (note #{@note_ids.size})"
    end

    def drawing(element, boxes)
      texts = element.xpath(".//w:txbxContent[not(ancestor::w:txbxContent)]", w: W)
      if texts.any? then boxes.concat(texts)
      elsif element.at_xpath(".//*[local-name()='blip' or local-name()='imagedata' or local-name()='chart']") then @images += 1
      end
      ""
    end

    def read_notes
      files = {}
      # Une note peut elle-même en appeler une : la liste s'allonge en la lisant.
      @note_ids.map do |kind, id|
        files[kind] ||= xml("word/#{kind}s.xml")&.root
        node = files[kind]&.element_children&.find { |element| val(element, "id") == id }
        paragraphs = node ? blocks(node).grep(Paragraph).reject(&:blank?) : []
        Paragraph.new(runs: paragraphs.flat_map { |paragraph| [*paragraph.runs, Run.new(text: " ")] })
      end
    end

    # Une cellule fusionnée garde sa place : vide à droite, vide dessous.
    def table(node, depth)
      rows = node.xpath("w:tr | w:sdt/w:sdtContent/w:tr | w:ins/w:tr", w: W).reject { |row| child(child(row, "trPr"), "del") }.map do |row|
        row.xpath("w:tc | w:sdt/w:sdtContent/w:tc", w: W).flat_map do |cell|
          props = child(cell, "tcPr")
          merged = child(props, "vMerge")
          covered = merged && val(merged) != "restart"
          [covered ? [] : blocks(cell, depth + 1), *Array.new((val(child(props, "gridSpan")).to_i - 1).clamp(0, 60)) { [] }]
        end
      end
      Table.new(rows: rows)
    end
  end
end
