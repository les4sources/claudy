module Maps
  # Les notes mises en forme d'un objet de réseau (Michael, 2026-12-29) : du
  # texte et sa mise en forme, jamais d'image ni de fichier. L'éditeur (Lexxy)
  # envoie du HTML ; Claude et l'API peuvent écrire du texte brut.
  module RichNotes
    TAGS = %w[p br strong b em i u s del mark a ul ol li h1 h2 h3 h4 h5 h6 blockquote pre code hr
              table thead tbody tr th td span div].freeze
    ATTRIBUTES = %w[href style start value colspan rowspan data-language].freeze

    module_function

    # Le HTML qu'on garde : assaini, ou vide si rien ne s'y lit.
    def clean(value)
      text = value.to_s.strip
      return "" if text.empty?

      text = from_text(text) unless markup?(text)
      html = sanitizer.sanitize(text, tags: TAGS, attributes: ATTRIBUTES).to_s.strip
      to_text(html).blank? ? "" : html
    end

    # Un paragraphe par ligne vide, un retour par saut de ligne.
    def from_text(text)
      ActionController::Base.helpers.simple_format(ERB::Util.html_escape(text), {}, sanitize: false).to_s
    end

    def to_text(html)
      html.present? ? ActionText::Content.new(html).to_plain_text.strip : ""
    end

    # « pression < 3 bar » est du texte ; `<p>` ouvre du HTML.
    def markup?(text) = text.match?(%r{</?[a-z][^>]*>}i)

    def sanitizer = @sanitizer ||= Rails::HTML5::SafeListSanitizer.new
  end
end
