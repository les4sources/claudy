module Bookkeeping
  module Details
    # Les ventes d'un client dans le listing annuel, hors TVA ou pour leur TVA.
    class VatCustomer < Base
      private

      def entity = @entity ||= LegalEntity.find(params[:structure])
      def year = params[:annee].to_i
      def party = @party ||= (ThirdParty.find(params[:client]) unless params[:client] == "aucun")
      def vat? = params[:part] == "tva"

      def title = party&.name || "(sans tiers)"
      def over = "#{vat? ? 'TVA' : 'Hors TVA'} · ventes de #{year} · #{entity.name}"

      def build_rows
        Accounting::Vat::CustomerListing.new(entity: entity, year: year).operations.select { |operation| operation.third_party == party }.filter_map do |operation|
          cents = operation.domestic[vat? ? 1 : 0]
          next if cents.zero?

          row(key: operation.entry.id, date: operation.entry.entry_date, label: operation.entry.label, sub: operation.entry.reference,
              entry_id: operation.entry.id, cents: cents)
        end
      end
    end
  end
end
