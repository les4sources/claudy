module Chat
  # Le texte d'un message : ce que l'éditeur sait écrire, et rien d'autre. Le
  # HTML reçu est relu nœud par nœud et RÉÉCRIT avec les seules balises
  # permises ; un collage ou une requête faite à la main ne passe rien de plus.
  #
  # Une mention est `<span class="mg-at" data-u="12">@Malau</span>` : son texte
  # est réécrit d'après la personne, on ne peut donc pas en travestir une.
  class Html
    Result = Data.define(:html, :text, :mentions, :mentions_all)

    TAGS = {
      "strong" => "strong", "b" => "strong", "em" => "em", "i" => "em", "u" => "u", "s" => "s", "strike" => "s", "del" => "s",
      "ul" => "ul", "ol" => "ol", "li" => "li", "blockquote" => "blockquote", "code" => "code", "pre" => "pre", "p" => "p", "div" => "p", "br" => "br"
    }.freeze
    BLOCKS = %w[p li pre blockquote br].freeze
    DROPPED = %w[script style title meta template iframe object svg math].freeze
    LINK = /\A(https?:\/\/|mailto:)\S+\z/i
    MAX_LENGTH = 40_000

    # `people` : les noms qu'une mention peut porter, par id de compte.
    def self.clean(html, people: Directory.names) = new(people).clean(html)

    def initialize(people)
      @people = people
      @mentions = []
      @all = false
    end

    def clean(html)
      root = Nokogiri::HTML5.fragment(html.to_s.first(MAX_LENGTH))
      out = trim(children(root))
      Result.new(html: to_text(out).blank? ? "" : out, text: to_text(out), mentions: @mentions.uniq, mentions_all: @all)
    end

    private

    def children(node) = node.children.map { |child| write(child) }.join

    def write(node)
      return ERB::Util.html_escape(node.text.delete("\u200B")) if node.text? || node.cdata?
      return "" if !node.element? || DROPPED.include?(node.name)
      return mention(node) if node.name == "span" && node["data-u"].present?
      return link(node) if node.name == "a"

      tag = TAGS[node.name]
      return children(node) if tag.nil?
      return "<br>" if tag == "br"

      "<#{tag}>#{children(node)}</#{tag}>"
    end

    def link(node)
      href = node["href"].to_s.strip
      return children(node) unless href.match?(LINK)

      %(<a href="#{ERB::Util.html_escape(href)}" target="_blank" rel="noopener noreferrer nofollow">#{children(node)}</a>)
    end

    def mention(node)
      if node["data-u"] == "all"
        @all = true
        return at("all", "canal")
      end
      id = node["data-u"].to_i
      return ERB::Util.html_escape(node.text) unless @people.key?(id)

      @mentions << id
      at(id, @people[id])
    end

    def at(id, name) = %(<span class="mg-at" data-u="#{id}">@#{ERB::Util.html_escape(name)}</span>)

    # Les lignes vides laissées en tête et en queue ne s'envoient pas.
    def trim(html) = html.gsub(%r{\A(?:<p>(?:\s|&nbsp;|\u00A0|<br>)*</p>|\s)+|(?:<p>(?:\s|&nbsp;|\u00A0|<br>)*</p>|\s)+\z}, "")

    def to_text(html)
      spaced = html.gsub(%r{</(?:#{BLOCKS.join('|')})>|<br>}, " ")
      Nokogiri::HTML5.fragment(spaced).text.tr("\u00A0", " ").squish
    end
  end
end
