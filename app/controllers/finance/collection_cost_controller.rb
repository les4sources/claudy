module Finance
  # Ce que coûte le fait d'être payé (issue #187).
  #
  # Le chiffre que personne ne connaît aujourd'hui : la commission Stripe, en
  # euros et en pourcentage du canal. C'est lui qui justifie de mettre le
  # virement en avant sur les emails de solde — un virement ne coûte pas de
  # commission, et sur des séjours à quatre chiffres l'écart est réel.
  #
  # Écran React (`app/frontend/pages/finance/collection_cost/index.tsx`).
  class CollectionCostController < ::InertiaController
    include AccountingReactScreen

    def index
      @from = parsed_date(params[:from]) || Date.current.beginning_of_year
      @to = parsed_date(params[:to]) || Date.current.end_of_year

      # Le calcul vit dans `Finance::CollectionCost` : le connecteur Claude lit
      # le même chiffre que cet écran.
      cout = Finance::CollectionCost.new(from: @from, to: @to)

      render inertia: {
        guide: guide_props,
        period: { from: @from.iso8601, to: @to.iso8601 },
        total: { gross_cents: cout.total_gross_cents, fees_cents: cout.total_fees_cents, rate_label: rate_label(cout.global_rate) },
        transfer_cents: cout.transfer_cents,
        transfer_detail: amount_detail("tresorerie", nature: "bank", sens: "entrees", statut: "toutes", du: @from.iso8601, au: @to.iso8601),
        rows: cout.rows.map { |row| cost_props(row) },
        fee_months: cout.fee_months.map { |row| fee_month_props(row) },
        deposit_url: finance_stripe_fee_invoices_path
      }
    end

    private

    # La BASE DE CALCUL se dit (epic #250, phase 2) : un compte en mode grand
    # livre se lit par transaction, pas par versement. Sans ce repère, deux
    # lignes du même tableau se compareraient alors qu'elles ne mesurent pas la
    # même chose.
    def basis_label(basis) = basis == :transaction ? "par transaction" : "par versement"

    def rate_label(rate) = rate && "#{helpers.number_with_precision(rate, precision: 2, separator: ',')} %"

    def cost_props(row)
      detail = ->(measure) { stripe_detail(row[:account_key], measure, @from, @to) }
      row.except(:rate, :basis).merge(rate_label: rate_label(row[:rate]), basis_label: basis_label(row[:basis]),
                                      details: { gross: detail.call("brut"), fees: detail.call("frais"), net: detail.call("net") })
    end

    def stripe_detail(key, measure, from, to) = amount_detail("stripe", compte: key, mesure: measure, du: from.iso8601, au: to.iso8601)

    def fee_month_props(row)
      invoice = row.invoice
      {
        key: "#{row.account_key}-#{row.month.iso8601}", account_key: row.account_key, month: row.month.to_s,
        month_label: I18n.l(row.month, format: "%B %Y"), label: row.label, basis_label: basis_label(row.basis),
        counted_cents: row.counted_fee_cents, detail: stripe_detail(row.account_key, "frais", row.month, row.month.end_of_month),
        declared_cents: row.declared_fee_cents,
        # Relevé automatiquement chez Stripe : à vérifier sur le PDF déposé.
        fetched: invoice&.fetched_from_stripe? || false, gap_cents: row.gap_cents, has_gap: row.gap?,
        reference: invoice&.reference.to_s,
        document_url: (rails_blob_path(invoice.document, disposition: "inline") if row.document?),
        remove_url: (finance_stripe_fee_invoice_path(invoice) if row.document?)
      }
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end
  end
end
