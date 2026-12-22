module Accounting
  module Vat
    # Un trimestre de déclaration, « 2026-T4 » dans l'adresse. Les structures
    # d'ici déclarent toutes par trimestre ; le dépôt et le paiement se font au
    # plus tard le 25 du mois qui suit.
    Quarter = Data.define(:year, :number) do
      def self.covering(date) = new(year: date.year, number: ((date.month - 1) / 3) + 1)
      def self.of_year(year) = (1..4).map { |number| new(year: year, number: number) }

      def self.parse(key)
        match = key.to_s.match(/\A(\d{4})-T([1-4])\z/)
        match && new(year: match[1].to_i, number: match[2].to_i)
      end

      def key = "#{year}-T#{number}"
      def label = "#{%w[1er 2e 3e 4e][number - 1]} trimestre #{year}"
      def starts_on = Date.new(year, ((number - 1) * 3) + 1, 1)
      def ends_on = starts_on.end_of_quarter
      def due_on = ends_on + 25
      def over?(on = Date.current) = on > ends_on
      def cover?(date) = (starts_on..ends_on).cover?(date)
    end
  end
end
