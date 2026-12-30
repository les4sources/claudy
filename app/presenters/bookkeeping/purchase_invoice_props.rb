module Bookkeeping
  # Les factures d'achat, côté liste et côté saisie. La fiche d'une facture vit
  # dans `PurchaseInvoiceSheetProps`.
  class PurchaseInvoiceProps < BaseProps
    FILTERS = %i[third_party_id team_id from to].freeze
    # Sous ce délai, l'échéance se remarque.
    SOON_DAYS = 7
    # Les factures qu'une note de crédit peut corriger.
    CREDITABLE_SHOWN = 500
    STATUS_SHAPES = {
      "to_process" => "wait", "to_validate" => "todo", "to_pay" => "pre", "paid" => "ok", "member_paid" => "ok", "disputed" => "no"
    }.freeze

    # Compensée : la dette reste ouverte tant que son écriture manque.
    def self.status(invoice)
      { kind: invoice.awaiting_offset_entry? ? "todo" : STATUS_SHAPES.fetch(invoice.status, "wait"), label: invoice.status_label }
    end

    def index(invoices, params:, sort:)
      today = Date.current
      overdue = invoices.select { |invoice| invoice.overdue?(today) }
      {
        invoices: invoices.map { |invoice| row(invoice, today) },
        totals: totals(params), sort: sort,
        overdue: { count: overdue.size, cents: overdue.sum(&:total_cents) },
        awaiting_refund: awaiting_refund,
        filters: FILTERS.index_with { |name| params[name].to_s },
        choices: { suppliers: records(ThirdParty.actives.suppliers.ordered), teams: records(Team.ordered) },
        urls: { index: view.finance_purchase_invoices_path, new_invoice: view.entity_open_path(view.new_finance_purchase_invoice_path),
                new_credit_note: view.entity_open_path(view.new_finance_purchase_invoice_path(kind: "credit_note")),
                archive: archive_url(:purchases) }
      }
    end

    def form(invoice)
      {
        invoice: {
          id: invoice.id, title: invoice.reference.presence || "Facture ##{invoice.id}", kind: invoice.kind, document: document(invoice),
          total_cents: invoice.total_cents.to_i.nonzero?, amounts_include_vat: invoice.amounts_include_vat,
          lines: invoice.purchase_invoice_lines.map { |line| form_line(line, invoice.amounts_include_vat) },
          **%i[credited_invoice_id third_party_id legal_entity_id number issued_on due_on payment_reference settled_via settled_on
               validation_team_id notes].index_with { |name| field(invoice.public_send(name)) },
          requires_validation: invoice.requires_validation
        },
        choices: form_choices,
        quick_supplier_url: view.quick_finance_third_parties_path
      }
    end

    # La pièce, et de quoi l'afficher à côté : un PDF, une image, ou rien (un
    # XML de facture électronique ne s'affiche pas).
    def document(invoice)
      return unless invoice.document.attached?

      blob = invoice.document.blob
      viewer = if blob.content_type == "application/pdf" then "pdf" elsif blob.image? then "image" end
      { name: blob.filename.to_s, format: blob.filename.extension.upcase, viewer: viewer, url: view.rails_blob_path(blob, disposition: "inline") }
    end

    private

    # Une boussole : les totaux portent sur TOUTES les factures, pas sur le
    # filtre. « À payer » dit ce qui reste à sortir, notes de crédit imputées et
    # paiements partiels déduits.
    def totals(params)
      PurchaseInvoice::STATUSES.map do |status|
        scope = PurchaseInvoice.invoices.with_status(status)
        cents = status == "to_pay" ? PurchaseInvoice.payable.includes(:cash_allocations).sum(&:remaining_cents) : scope.sum(:total_cents)
        current = params[:status] == status
        query = params.to_unsafe_h.slice("legal_entity_id", "sort", *FILTERS.map(&:to_s)).merge("status" => (status unless current)).compact_blank
        { status: status, label: PurchaseInvoice::STATUS_LABELS[status], count: scope.count, cents: cents, current: current,
          url: view.finance_purchase_invoices_path(query) }
      end
    end

    # Les notes de crédit dont le fournisseur nous doit encore l'argent.
    def awaiting_refund
      notes = PurchaseInvoice.awaiting_refund.includes(:third_party, :cash_allocations, :credited_invoice).to_a
      return if notes.empty?

      { count: notes.size, cents: notes.sum(&:remaining_cents), url: view.finance_purchase_invoices_path(status: "to_pay") }
    end

    def row(invoice, today)
      {
        id: invoice.id, url: view.finance_purchase_invoice_path(invoice), issued_on: long_date(invoice.issued_on), due: due(invoice, today),
        supplier: invoice.third_party.name, number: invoice.number.presence, credit_note: invoice.credit_note?, entity: invoice.legal_entity&.name,
        status: self.class.status(invoice), missing_vat: invoice.quality_flags.include?("no_vat_number"),
        teams: invoice.purchase_invoice_lines.filter_map { |line| line.team&.name }.uniq,
        unallocated_cents: invoice.total_cents - invoice.lines_total_cents,
        total_cents: invoice.signed_total_cents, double_signature: invoice.double_signature?
      }
    end

    def due(invoice, today)
      return if invoice.due_on.nil? || invoice.credit_note?

      late = invoice.days_overdue(today)
      left = (invoice.due_on - today).to_i
      settled = PurchaseInvoice::SETTLED_STATUSES.include?(invoice.status)
      hint = if late.positive? then "en retard de #{late} j"
             elsif settled || left.negative? then nil
             elsif left.zero? then "aujourd’hui"
             else "dans #{left} j"
             end
      { date: long_date(invoice.due_on), hint: hint, late: late.positive?, soon: hint.present? && late.zero? && left <= SOON_DAYS }
    end

    # Une ligne enregistrée, ou lue d'un mail avec son montant, garde son taux ;
    # une ligne vide part à 21 %. Le montant est celui qu'on tape : HTVA, ou TVA
    # comprise si la facture est saisie ainsi.
    def form_line(line, included)
      known = line.persisted? || line.amount_cents.to_i.nonzero?
      { id: line.id, account_id: field(line.general_account_id), team_id: field(line.team_id), label: line.label.to_s,
        amount_cents: (included ? line.amount_cents.to_i : line.net_amount_cents).nonzero?,
        vat_rate: (known ? line.vat_rate : PurchaseInvoiceLine::DEFAULT_VAT_RATE).to_s }
    end

    def form_choices
      {
        kinds: choices(PurchaseInvoice::KIND_LABELS), suppliers: records(ThirdParty.actives.suppliers.ordered),
        entities: records(LegalEntity.actives.ordered), teams: records(Team.ordered), accounts: records(GeneralAccount.actives.ordered, :to_s),
        humans: records(Human.ordered_all), vat_rates: PurchaseInvoiceLine::VAT_RATES.map { |rate| { value: rate.to_s, label: "#{rate} %" } },
        creditable: PurchaseInvoice.invoices.includes(:third_party).ordered.limit(CREDITABLE_SHOWN).map { |invoice| creditable(invoice) }
      }
    end

    # Le fournisseur se tape dans la recherche ; le modèle en refuse un autre.
    def creditable(invoice)
      { value: invoice.id.to_s, label: [invoice.third_party&.name, "n° #{invoice.number.presence || "##{invoice.id}"}", long_date(invoice.issued_on),
                                        view.number_to_currency(invoice.total_cents / 100.0)].join(" · ") }
    end
  end
end
