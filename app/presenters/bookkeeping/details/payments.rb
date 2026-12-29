module Bookkeeping
  module Details
    # Les paiements encaissés sur une période.
    class Payments < Base
      private

      def title = "Paiements encaissés"
      def over = period_label(day(:du), day(:au)).upcase_first

      def build_rows
        scope = Payment.where(created_at: day(:du).beginning_of_day..day(:au).end_of_day, status: "paid")
        scope.includes(stay: :customer, coworking_pack: :customer).order(:created_at).map do |payment|
          stay = payment.stay
          name = stay ? stay.decorate.display_name.presence || "Séjour ##{stay.id}" : payment.coworking_pack&.customer&.name
          row(key: payment.id, date: payment.created_at, label: name || "Paiement", sub: stay ? "Séjour ##{stay.id}" : "Coworking",
              cents: payment.amount_cents, url: (view.stay_path(stay) if stay))
        end
      end
    end
  end
end
