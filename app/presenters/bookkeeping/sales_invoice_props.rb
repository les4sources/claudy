module Bookkeeping
  # Les factures de vente : le registre, la saisie, la fiche, et la reprise des
  # écritures déjà au grand livre.
  class SalesInvoiceProps < BaseProps
    FILTERS = %i[status type third_party_id from to q].freeze
    # Les factures qu'une note de crédit peut corriger.
    CREDITABLE_SHOWN = 300

    def index(invoices, params:)
      {
        invoices: invoices.map { |invoice| row(invoice) },
        filters: FILTERS.index_with { |name| params[name].to_s },
        choices: { statuses: choices(SalesInvoice::STATUS_LABELS), kinds: choices(SalesInvoice::KIND_LABELS),
                   third_parties: records(ThirdParty.where(id: SalesInvoice.select(:third_party_id)).ordered) },
        urls: { index: view.finance_sales_invoices_path, new_invoice: view.new_finance_sales_invoice_path,
                new_credit_note: view.new_finance_sales_invoice_path(type: "credit_note"),
                attachable: view.attachable_finance_sales_invoices_path(legal_entity_id: params[:legal_entity_id]), invoicing: view.invoicing_path,
                archive: archive_url(:sales) }
      }
    end

    # Une facture sans réservation : son tiers, ses lignes, son écriture.
    def open_form(invoice)
      {
        invoice: common(invoice).merge(
          kind: invoice.kind, third_party_id: field(invoice.third_party_id), credited_invoice_id: field(invoice.credited_invoice_id),
          posted: invoice.posted?, lines: invoice.sales_invoice_lines.map { |line| form_line(line) }
        ),
        choices: {
          kinds: choices(SalesInvoice::KIND_LABELS), entities: entities, teams: records(Team.order(:name)),
          third_parties: records(ThirdParty.actives.ordered.to_a | [invoice.third_party].compact),
          accounts: records(GeneralAccount.actives.in_class(7).ordered, :to_s),
          vat_rates: SalesInvoiceLine::VAT_RATES.map { |rate| { value: rate.to_s, label: "#{rate} %" } },
          creditable: creditable(invoice)
        },
        new_third_party_url: view.new_finance_third_party_path
      }
    end

    # La facture d'une réservation : la recette passe par le séjour, il n'y a
    # ni tiers ni ligne à donner.
    def booked_form(invoice)
      { invoice: common(invoice).merge(allocated: invoice.persisted? && invoice.cash_allocations.any?), choices: { entities: entities } }
    end

    # Ce qu'on facture, et la facture qui l'a peut-être déjà fait.
    def source(source)
      linked = SalesInvoiceSource.find_by(source_type: source.class.name, source_id: source.id)&.sales_invoice
      dates = [source.try(:arrival_date), source.try(:departure_date)]
      {
        label: source.try(:decorate)&.try(:display_name).presence || "#{source.class.name} ##{source.id}",
        dates: (dates.map { |date| long_date(date) }.join(" → ") if dates.all?),
        invoiced: linked && { number: linked.number, url: view.finance_sales_invoice_path(linked) }
      }
    end

    # La facture existe déjà et couvre aussi cette réservation (Michael,
    # 2026-12-30) : celles du même client d'abord.
    def existing(source)
      invoices = SalesInvoices::AttachSource.accepting.ordered.includes(:third_party, :customer, sales_invoice_sources: :source).limit(CREDITABLE_SHOWN)
      same, others = invoices.partition { |invoice| source.try(:customer_id) && invoice.customer_id == source.customer_id }
      { options: (same + others).map { |invoice| invoice_choice(invoice) }, source: "#{Invoicing::Queue::KINDS.key(source.class)}-#{source.id}",
        url: view.finance_sales_invoice_sources_path }
    end

    def sheet(invoice)
      allocations = invoice.cash_allocations.includes(:cash_entry, :general_account, :team).ordered.to_a
      {
        invoice: {
          label: invoice.label, status: self.class.status(invoice), credit_note: invoice.credit_note?, total_cents: invoice.total_cents,
          remaining_cents: (invoice.remaining_cents unless invoice.paid? || invoice.credit_note?),
          issued_on: long_date(invoice.issued_on), entity: invoice.legal_entity.name, third_party: invoice.third_party&.name,
          customer: customer(invoice), payment_reference: invoice.payment_reference.presence, notes: invoice.notes.presence,
          credited_invoice: linked(invoice.credited_invoice),
          credit_notes: (invoice.credit_note? ? [] : invoice.credit_notes.ordered).map { |note| linked(note) }
        },
        document: document(invoice), lines: lines(invoice), posting: posting(invoice),
        allocations: allocations.map { |allocation| allocation_row(allocation) },
        sources: sources(invoice), attach_source: attach_source(invoice), withdraw: withdraw(invoice, allocations),
        urls: { index: view.finance_sales_invoices_path, edit: view.edit_finance_sales_invoice_path(invoice), unallocated: view.finance_unallocated_cash_entries_path,
                credit_note: (view.new_finance_sales_invoice_path(type: "credit_note", credited_invoice_id: invoice.id) if invoice.on_issue? && !invoice.credit_note?) }
      }
    end

    def attachable(previews, entity:, year:)
      {
        entity: entity.name, year: year, ready: previews.count(&:ready?),
        years: [year - 1, year, year + 1].map do |other|
          { label: other.to_s, href: view.attachable_finance_sales_invoices_path(legal_entity_id: entity.id, year: other), current: other == year }
        end,
        entries: previews.map { |preview| preview_row(preview) }, third_parties: records(ThirdParty.actives.ordered),
        urls: { index: view.finance_sales_invoices_path(legal_entity_id: entity.id), attach: view.attach_finance_sales_invoices_path,
                attach_all: view.attach_all_finance_sales_invoices_path(legal_entity_id: entity.id, year: year) }
      }
    end

    # Le statut vient du rapprochement et des notes de crédit, jamais d'une case.
    def self.status(invoice)
      return { kind: "ok", label: invoice.status_label } if invoice.paid?

      invoice.credit_note? ? { kind: "todo", label: "À imputer ou à rembourser" } : { kind: "pre", label: invoice.status_label }
    end

    private

    def row(invoice)
      {
        id: invoice.id, url: view.finance_sales_invoice_path(invoice), number: invoice.number, credit_note: invoice.credit_note?,
        issued_on: long_date(invoice.issued_on), entity: invoice.legal_entity.name, customer: invoice.customer_name,
        sources: invoice.sales_invoice_sources.map(&:source_label),
        total_cents: invoice.credit_note? ? -invoice.total_cents : invoice.total_cents,
        remaining_cents: (invoice.remaining_cents unless invoice.credit_note? || invoice.paid?),
        status: self.class.status(invoice), paid_on: (long_date(invoice.paid_on) if invoice.paid?)
      }
    end

    def common(invoice)
      {
        id: invoice.id, title: invoice.persisted? ? invoice.label : "Nouvelle facture", total_cents: invoice.total_cents.to_i.nonzero?,
        document: document(invoice), **%i[legal_entity_id number issued_on notes].index_with { |name| field(invoice.public_send(name)) }
      }
    end

    # Une structure exemptée facture à 0 % : le formulaire s'y règle.
    def entities
      LegalEntity.actives.ordered.map { |entity| { value: entity.id.to_s, label: entity.name, vat_subject: entity.vat_regime == "subject" } }
    end

    def form_line(line)
      { id: line.id, account_id: field(line.general_account_id), team_id: field(line.team_id), label: line.label.to_s,
        amount_cents: line.net_amount_cents.nonzero?, vat_rate: line.vat_rate.to_s }
    end

    def creditable(invoice)
      SalesInvoice.invoices.where.not(id: invoice.id).ordered.includes(:third_party, :customer).limit(CREDITABLE_SHOWN).map do |other|
        invoice_choice(other)
      end
    end

    def invoice_choice(invoice)
      { value: invoice.id.to_s, label: [invoice.number, invoice.customer_name || "—", view.number_to_currency(invoice.total_cents / 100.0)].join(" · ") }
    end

    def document(invoice)
      return unless invoice.persisted? && invoice.document.attached?

      blob = invoice.document.blob
      { name: blob.filename.to_s, format: blob.filename.extension.upcase, viewer: (blob.image? ? "image" : "pdf"),
        url: view.rails_blob_path(blob, disposition: "inline"), download_url: view.rails_blob_path(blob, disposition: "attachment") }
    end

    def lines(invoice)
      invoice.sales_invoice_lines.includes(:general_account, :team).map do |line|
        { id: line.id, account: line.general_account&.code, label: line.display_label, team: line.team&.name, net_cents: line.net_amount_cents,
          vat_cents: line.vat_cents.to_i, vat_rate: line.vat_rate, total_cents: line.amount_cents }
      end
    end

    # Comment elle arrive au grand livre : par le séjour qu'on encaisse, par une
    # écriture reprise, ou par la sienne.
    def posting(invoice)
      entry = invoice.journal_entry
      mode = if invoice.on_payment? then "on_payment" elsif invoice.attached? then "attached" elsif entry then "posted" else "pending" end
      { mode: mode, entry: entry && { reference: entry.reference, url: view.finance_journal_entry_path(entry) } }
    end

    def allocation_row(allocation)
      entry = allocation.cash_entry
      { id: allocation.id, label: allocation.label.presence || allocation.general_account.to_s, team: allocation.team&.name, cents: allocation.amount_cents,
        entry: entry && { date: long_date(entry.entry_date), url: view.finance_cash_entry_path(entry) } }
    end

    def sources(invoice)
      detachable = SalesInvoices::DetachSource.allowed?(invoice)
      invoice.sales_invoice_sources.includes(:source).order(:id).map do |link|
        source = link.source
        { id: link.id, label: link.source_label, url: (view.stay_path(source) if source.is_a?(Stay)),
          dates: dates(source.try(:arrival_date) || source.try(:from_date), source.try(:departure_date) || source.try(:to_date)),
          cents: source.try(:total_amount_cents) || source.try(:price_cents),
          detach_url: (view.finance_sales_invoice_source_path(link) if detachable) }
      end
    end

    # Les réservations encore dans la file Facturation, celles du même client
    # d'abord : une facture OkiOki peut en couvrir plusieurs.
    def attach_source(invoice)
      return unless invoice.on_payment? && !invoice.credit_note?

      same, others = Invoicing::Queue.new.requested.partition do |line|
        invoice.customer_id && line.record.try(:customer_id) == invoice.customer_id
      end
      { url: view.finance_sales_invoice_sources_path, invoice_id: invoice.id.to_s,
        options: (same + others).map do |line|
          amount = view.number_to_currency(line.price_cents / 100.0) unless line.priceless?
          { value: "#{line.kind}-#{line.id}", label: [line.label, dates(line.from_date, line.to_date), amount].compact.join(" · ") }
        end }
    end

    def dates(from, to)
      return unless from

      [from, to].compact.uniq.map { |date| long_date(date) }.join(" → ")
    end

    # Une facture rattachée se retire même payée : ses encaissements
    # redeviennent de simples imputations au 400000, l'écriture reprise reste.
    def withdraw(invoice, allocations)
      return if allocations.any? && !invoice.attached?

      consequence = if invoice.attached?
                      "Son écriture reprise reste au grand livre#{', ses encaissements redeviennent de simples imputations au 400000' if allocations.any?}."
                    elsif invoice.posted? then "Son écriture sera contre-passée."
                    end
      { url: view.finance_sales_invoice_path(invoice), consequence: consequence }
    end

    def customer(invoice)
      return unless invoice.customer

      { name: invoice.customer_name.presence || "Client ##{invoice.customer_id}", url: view.customer_path(invoice.customer) }
    end

    def linked(invoice)
      invoice && { number: invoice.number, url: view.finance_sales_invoice_path(invoice), cents: invoice.total_cents }
    end

    def preview_row(preview)
      entry = preview.entry
      { id: entry.id, reference: entry.reference, date: long_date(entry.entry_date), label: entry.label, error: preview.error,
        number: preview.number.to_s, total_cents: preview.total_cents, credit_note: preview.kind == "credit_note", third_party: preview.third_party&.name }
    end
  end
end
