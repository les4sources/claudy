module Invoicing
  # La Facturation (`invoicing/index`) : ce qui reste à facturer, passé puis à
  # venir, et l'historique des envois, une année à la fois. La file et ses
  # règles sont dans `Invoicing::Queue`.
  class PageProps
    def initialize(view:, queue: Invoicing::Queue.new)
      @view = view
      @queue = queue
    end

    def index(year:)
      sent_year = queue.sent_year_for(year)
      {
        past: queue.requested_past.map { |line| requested(line) },
        upcoming: queue.requested_upcoming.map { |line| requested(line) },
        unpriced: queue.undefined_tier.map { |line| { **row(line), since: (long_date(line.from_date) if line.from_date) } },
        sent: queue.sent_for_year(sent_year).map { |line| sent(line, sent_year) },
        sent_years: queue.sent_years.map do |known, count|
          { label: known&.to_s || "Sans date", href: view.invoicing_path(year: year_param(known)), current: known == sent_year, count: count }
        end
      }
    end

    private

    attr_reader :view, :queue

    # Enregistrer la facture pose aussi `invoice_status = "sent"` (epic #240) :
    # on garde son numéro, sa date et son PDF plutôt qu'une case cochée.
    def requested(line)
      { **row(line), invoice_url: view.new_finance_sales_invoice_path(kind: line.kind, source_id: line.id) }
    end

    # Le chemin inverse, pour une facture marquée envoyée par erreur.
    def sent(line, year)
      { **row(line), reopen_url: view.invoicing_status_path(kind: line.kind, id: line.id, invoice_status: Invoicing::Queue::REQUESTED, year: year_param(year)) }
    end

    def row(line)
      {
        key: "#{line.kind}-#{line.id}",
        label: line.label,
        group: line.sublabel,
        # Le séjour s'ouvre en panneau ; une réservation d'avant les séjours, sur sa page.
        stay: line.stay.present?,
        url: record_url(line),
        dates: ("#{long_date(line.from_date)} → #{long_date(line.to_date)}" if line.from_date && line.to_date),
        kind: Invoicing::Queue::KIND_LABELS.fetch(line.kind, line.kind),
        amount_cents: (line.price_cents unless line.priceless?)
      }
    end

    def record_url(line)
      return view.stay_path(line.stay) if line.stay

      line.kind == "booking" ? view.booking_path(line.record) : view.space_booking_path(line.record)
    end

    def year_param(year) = year || Invoicing::Queue::UNDATED_YEAR_PARAM

    def long_date(date) = view.l(date, format: "%-d %B %Y")
  end
end
