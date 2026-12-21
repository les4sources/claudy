module Guide
  module Tables
    # Les personnes d'une colonne « Personne » : un `Human` de Claudy quand on
    # le reconnaît, sinon le nom tel qu'il est écrit. « Mag et Seb » donne deux
    # personnes ; « Seb » retrouve « Sébastien » s'il est le seul à commencer
    # ainsi.
    class People
      SEPARATORS = /\s*(?:,|;|&|\+|\/|\bet\b|\n)\s*/i

      def self.split(text) = text.to_s.split(SEPARATORS).map(&:strip).compact_blank

      def self.fold(text) = I18n.transliterate(text.to_s.downcase).gsub(/[^a-z0-9 ]/, " ").squish

      def initialize(humans = Human.all)
        @humans = humans.map { |human| [human.id, fold_name(human.name)] }
      end

      # Une valeur reçue (texte, tableau d'ids ou de noms) → [id, "Nom libre", …].
      def resolve(value)
        items = value.is_a?(Array) ? value : self.class.split(value)
        items.flat_map { |item| item.is_a?(String) && !item.match?(/\A\d+\z/) ? self.class.split(item) : [item] }
             .map { |item| item.is_a?(String) && !item.match?(/\A\d+\z/) ? match(item) : item.to_i }
             .uniq
      end

      def match(name)
        key = self.class.fold(name)
        return name if key.empty?

        exact = @humans.select { |_, full| full == key }
        return exact.first.first if exact.size == 1

        first = @humans.select { |_, full| full.split.first == key }
        return first.first.first if first.size == 1

        if key.length >= 3 && !key.include?(" ")
          prefix = @humans.select { |_, full| full.split.first.to_s.start_with?(key) }
          return prefix.first.first if prefix.size == 1
        end
        name
      end

      private

      def fold_name(name) = self.class.fold(name)
    end
  end
end
