require "prawn"

module Documents
  module Export
    # Un document Markdown lu en blocs simples, que le PDF et l'ODT dessinent
    # chacun à leur façon. On part du HTML de `Guide::Markdown` : ce qu'on
    # exporte est ce qu'on lit à l'écran.
    class Blocks
      Heading = Struct.new(:level, :runs)
      Paragraph = Struct.new(:runs)
      List = Struct.new(:ordered, :start, :items) do
        def tasks? = items.any? { |item| !item.checked.nil? }
      end
      # `checked` : vrai ou faux pour une case à cocher, `nil` pour une puce.
      Item = Struct.new(:checked, :blocks)
      # `rows` : l'en-tête d'abord ; une cellule est une suite de `Run`.
      Table = Struct.new(:rows, :aligns) do
        # Seule la première cellule est remplie (Word y avait fusionné la
        # ligne) : elle prend toute la largeur.
        def self.whole?(cells) = cells.size > 1 && cells.first.any? && cells.drop(1).all?(&:empty?)
      end
      Quote = Struct.new(:blocks)
      Code = Struct.new(:text)
      Rule = Class.new
      # Une image rangée avec un document, en pixels.
      Image = Struct.new(:data, :type, :width, :height, :alt)

      # Un morceau de texte d'une même mise en forme ; « \n » est un retour à la ligne.
      Run = Struct.new(:text, :bold, :italic, :strike, :code, :href, keyword_init: true)

      STYLES = { "strong" => :bold, "b" => :bold, "em" => :italic, "i" => :italic, "del" => :strike, "code" => :code }.freeze
      CONTAINERS = %w[p h1 h2 h3 h4 h5 h6 ul ol table blockquote pre hr div].freeze

      def self.read(markdown)
        new.blocks(Guide::Markdown.new(markdown, resolve_links: false, embed_videos: false).document.children)
      end

      # Une ligne de liste mêle texte nu et blocs : le texte nu fait un paragraphe.
      def blocks(nodes)
        nodes.chunk_while { |before, after| !block?(before) && !block?(after) }.flat_map do |group|
          block?(group.first) ? block(group.first) : flow(group)
        end
      end

      private

      def block?(node) = CONTAINERS.include?(node.name)

      def block(node)
        case node.name
        when "p" then flow(node.children)
        when /\Ah([1-6])\z/ then [Heading.new(Regexp.last_match(1).to_i, inline(node))]
        when "ul", "ol" then [list(node)]
        when "table" then [table(node)]
        when "blockquote" then [Quote.new(blocks(node.children))]
        when "pre" then [Code.new(node.text.chomp)]
        when "hr" then [Rule.new]
        else blocks(node.children)
        end
      end

      # Du texte, coupé là où une image prend sa propre ligne.
      def flow(nodes)
        nodes.map { |node| (image(node) if node.name == "img") || node }.chunk_while { |*pair| pair.none?(Image) }.flat_map do |group|
          next group if group.first.is_a?(Image)

          runs = trim(group.flat_map { |node| runs(node) })
          runs.empty? ? [] : [Paragraph.new(runs)]
        end
      end

      READERS = { "image/png" => Prawn::Images::PNG, "image/jpeg" => Prawn::Images::JPG }.freeze
      private_constant :READERS

      # `nil` pour une image d'ailleurs, ou que le PDF ne sait pas dessiner : son nom la remplace.
      def image(node)
        blob = Images.find(node["src"])
        return unless blob && READERS.key?(blob.content_type)

        data = blob.download
        size = READERS[blob.content_type].new(data)
        Image.new(data, blob.content_type, size.width, size.height, node["alt"].to_s)
      rescue ActiveStorage::FileNotFoundError, Prawn::Errors::UnsupportedImageType
        nil
      end

      def list(node)
        items = node.element_children.map do |item|
          box = item.at_xpath("./input[@type='checkbox'] | ./p[1]/input[@type='checkbox']")
          Item.new(box && box.key?("checked"), blocks(item.children))
        end
        List.new(node.name == "ol", (node["start"] || 1).to_i, items)
      end

      def table(node)
        rows = node.css("tr").map { |row| row.element_children.to_a }
        Table.new(rows.map { |cells| cells.map { |cell| inline(cell) } }, rows.first.to_a.map { |cell| cell["align"]&.to_sym || :left })
      end

      def inline(node) = trim(node.children.flat_map { |child| runs(child) })

      def runs(node, style = {})
        return [Run.new(text: node.text.gsub(/[ \t\r\n]+/, " "), **style)] if node.text?

        case node.name
        when "br" then [Run.new(text: "\n", **style)]
        when "img" then [Run.new(text: "[Image#{" : #{node['alt']}" if node['alt'].present?}]", **style, italic: true)]
        when "a"
          return [] if node["class"] == "anchor"

          nested(node, node["href"].to_s.match?(/\A(https?:|mailto:|tel:)/i) ? style.merge(href: node["href"]) : style)
        else nested(node, STYLES.key?(node.name) ? style.merge(STYLES[node.name] => true) : style)
        end
      end

      def nested(node, style) = node.children.flat_map { |child| runs(child, style) }

      # Sans espace au bord d'une ligne.
      def trim(runs)
        kept = runs.each_with_object([]) do |run, all|
          run.text = run.text.lstrip if run.text != "\n" && (all.empty? || all.last.text.end_with?("\n"))
          all.last.text = all.last.text.rstrip if run.text == "\n" && all.any? && all.last.text != "\n"
          all << run unless run.text.empty?
        end
        kept.pop while kept.last && kept.last.text.strip.empty?
        kept.last.text = kept.last.text.rstrip if kept.any?
        kept.reject { |run| run.text.empty? }
      end
    end
  end
end
