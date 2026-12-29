module Accounting
  module Vat
    # Le listing annuel des clients assujettis (dépôt pour le 31 mars) : par
    # client belge identifié à la TVA, le hors TVA et la TVA de l'année, à
    # partir de 250 € hors TVA. Un client qui ne fait que des opérations
    # exemptées (art. 44, comme la fondation) n'y figure pas.
    class CustomerListing
      THRESHOLD_CENTS = 250_00
      STATES = {
        listed: "À reprendre",
        small: "Sous 250 €",
        exempt: "Exempté (art. 44)",
        foreign: "Numéro étranger",
        no_number: "Sans numéro de TVA"
      }.freeze

      Row = Struct.new(:third_party, :vat_number, :base_cents, :vat_cents, :state, keyword_init: true)

      attr_reader :year

      def initialize(entity:, year:)
        @entity = entity
        @year = year
      end

      def rows
        @rows ||= operations.group_by(&:third_party).filter_map do |party, list|
          base, vat = list.map(&:domestic).transpose.map(&:sum)
          next if base.zero? && vat.zero?

          number = number_of(party)
          Row.new(third_party: party, vat_number: number, base_cents: base, vat_cents: vat, state: state_of(party, number, base))
        end.sort_by { |row| [STATES.keys.index(row.state), -row.base_cents] }
      end

      def listed = rows.select { |row| row.state == :listed }
      def pending = operations.select(&:needs)

      # Les ventes de l'année.
      def operations
        @operations ||= begin
          reader = Reader.new(@entity)
          reader.operations(reader.scope.where(entry_date: Date.new(year, 1, 1)..Date.new(year, 12, 31))).select(&:sale?)
        end
      end

      private

      def number_of(party)
        Reservations::VatNumber.normalize(party&.vat_number.presence || party&.customer&.vat_number)
      end

      def state_of(party, number, base)
        return :no_number if number.blank?
        return :foreign unless number.start_with?("BE")
        return :exempt if party.vat_exempt?

        base > THRESHOLD_CENTS ? :listed : :small
      end
    end
  end
end
