module Bookkeeping
  module Details
    # Les séjours au départ d'une période, pour leur montant facturé.
    class Stays < Base
      private

      def title = "Séjours facturés"
      def over = "Au départ #{period_label(day(:du), day(:au))}"

      def build_rows
        Stay.where(departure_date: day(:du)..day(:au)).includes(:customer).order(:departure_date, :id).map do |stay|
          row(key: stay.id, date: stay.departure_date, label: stay.decorate.display_name.presence || "Séjour ##{stay.id}",
              sub: "Séjour ##{stay.id}", cents: stay.total_amount_cents, url: view.stay_path(stay))
        end
      end
    end
  end
end
