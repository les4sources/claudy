module Bookkeeping
  module Details
    # Ce que Stripe a encaissé, prélevé ou versé pour un compte. Comme
    # `Finance::CollectionCost` : versement par versement, ou transaction par
    # transaction quand le compte est tenu en grand livre.
    class Stripe < Base
      MEASURES = { "brut" => "Encaissé par carte", "frais" => "Commissions", "net" => "Net reçu" }.freeze

      private

      def measure = MEASURES.key?(params[:mesure]) ? params[:mesure] : "brut"
      def title = payout ? "Versement du #{long_date(payout.arrival_date)}" : MEASURES.fetch(measure)

      def over
        dates = period_label(day(:du), day(:au)) if params[:du].present? && !payout
        [StripeService.label_for(key), (MEASURES.fetch(measure) if payout), params[:categorie].presence, dates, (month_name(month) if month)].compact_blank.join(" · ")
      end

      def key = payout ? payout.account_key : params[:compte].to_s
      def payout = @payout ||= (StripePayout.find(params[:versement]) if params[:versement].present?)
      def ledger? = CashAccount.stripe_ledger.exists?(stripe_account_key: key)

      def build_rows
        return transaction_rows(payout.component_transactions) if payout
        return transaction_rows(uncovered) if params.key?(:categorie)

        ledger? ? transaction_rows(ledger_transactions) : payout_rows
      end

      def payout_rows
        scope = StripePayout.for_account(key).where(arrival_date: day(:du)..day(:au)).includes(:stripe_balance_transactions).order(:arrival_date, :id)
        scope.map do |item|
          cents = { "brut" => :gross_cents, "frais" => :fees_cents, "net" => :amount_cents }.fetch(measure)
          row(key: item.id, date: item.arrival_date, label: "Versement", sub: item.stripe_id, cents: item.public_send(cents),
              detail: Details.path(view, kind, versement: item.id, mesure: measure))
        end
      end

      def ledger_transactions
        StripeBalanceTransaction.for_account(key).where(occurred_at: day(:du).beginning_of_day..day(:au).end_of_day)
      end

      # Une catégorie de vente que rien ne range encore, sur tout l'historique.
      def uncovered
        StripeBalanceTransaction.for_account(key).revenue.where(category: params[:categorie] == "aucune" ? nil : params[:categorie])
      end

      def transaction_rows(scope)
        scope = scope.where(occurred_at: month.beginning_of_day..month.end_of_month.end_of_day) if month
        list = scope.ordered.includes(payment: { stay: :customer }).filter_map do |item|
          cents = cents_of(item)
          [item, cents] unless cents.zero?
        end
        if month.nil? && list.size > LONG_LIST
          return month_rows(list.group_by { |item, _| item.occurred_at.to_date.beginning_of_month }.transform_values { |group| group.sum(&:last) })
        end

        list.map { |item, cents| transaction_row(item, cents) }
      end

      # Au grand livre, seules les ventes font le net ; un versement, lui, se
      # referme avec toutes ses transactions.
      def cents_of(item)
        case measure
        when "brut" then item.revenue? ? item.gross_cents : 0
        when "net" then item.revenue? || payout ? item.net_cents : 0
        else
          fee = item.kind == "stripe_fee" ? -item.net_cents : 0
          item.revenue? || payout ? item.fee_cents + fee : fee
        end
      end

      def transaction_row(item, cents)
        stay = item.stay
        row(key: item.id, date: item.occurred_at, label: stay&.customer&.name || item.description.presence || item.category.presence || "Transaction",
            sub: [("Séjour ##{stay.id}" if stay), item.category, item.stripe_id].compact_blank.join(" · "), cents: cents, url: (view.stay_path(stay) if stay))
      end
    end
  end
end
