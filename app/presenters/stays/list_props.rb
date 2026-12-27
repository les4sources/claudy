module Stays
  # La liste des séjours, un trimestre à la fois (`stays/index`), et les
  # derniers séjours créés (`stays/recent`). Les séjours arrivent décorés, leurs
  # associations préchargées.
  class ListProps
    INVOICE_KINDS = { "requested" => "todo", "sent" => "ok" }.freeze

    def initialize(view:)
      @view = view
    end

    # `amounts` : ce que `Stays::IndexAmounts` a calculé pour toute la page.
    def index(stays, amounts:, filter:, query:, quarter:, counts:, number: nil, referral: nil)
      @filter = filter
      @query = query
      @quarter = quarter
      searching = query.present?
      {
        stays: stays.map { |stay| row(stay, amounts[stay.id]) },
        due_cents: (stays.sum { |stay| amounts[stay.id].balance_due_cents } if filter.balance_due?),
        query: query,
        number: number,
        filtered: filter.active?,
        period: (period(counts) unless searching),
        statuses: [nil, *IndexFilter::STATUSES.keys].map do |status|
          { label: status ? view.stay_status_label(status) : "Tous", href: address(status: status || IndexFilter::ALL),
            current: status ? filter.status == status : filter.all_statuses? }
        end,
        toggles: toggles,
        referral: referral,
        categories: Stay::CATEGORIES.map { |value, label| { value: value, label: label } },
        urls: { new: view.new_stay_path, recent: view.recent_stays_path, clear: address(q: nil),
                bookings: view.bookings_path, space_bookings: view.space_bookings_path }
      }
    end

    def recent(stays, source:)
      {
        stays: stays.map do |stay|
          { id: stay.id, name: stay.contact_line, url: view.stay_path(stay), dates: stay.date_range, source: view.stay_source_label(stay.source),
            status: stay.status_pill, total_cents: stay.total_amount_cents.to_i, imposed: stay.price_overridden?,
            created_on: view.l(stay.created_at.to_date, format: "%-d %B %Y") }
        end,
        sources: [nil, *Stay::SOURCES].map do |value|
          { label: value ? view.stay_source_label(value) : "Tous", href: view.recent_stays_path({ source: value }.compact), current: source == value }
        end,
        urls: { index: view.stays_path, new: view.new_stay_path }
      }
    end

    private

    attr_reader :view, :filter, :query, :quarter

    def row(stay, amount)
      platform = stay.primary_bookable&.try(:platform)
      deadline = ResponseDeadline.for(stay)
      {
        id: stay.id,
        url: view.stay_path(stay),
        # Le nom porté par la réservation d'origine quand le client est un fourre-tout.
        name: stay.display_name.presence || "Sans client",
        email: stay.customer&.email.presence,
        platform: (platform if platform.in?(StayDecorator::PLATFORM_ICONS)),
        referral: stay.referral_label,
        # Un séjour sans date d'arrivée (import) a son propre groupe.
        month: stay.arrival_date ? view.l(stay.arrival_date, format: "%B %Y").upcase_first : "Sans date d’arrivée",
        # L'année est déjà dans l'intertitre du mois.
        dates: stay.date_range.to_s.delete_suffix(" #{stay.arrival_date&.year}"),
        status: stay.status_pill,
        canceled: stay.canceled?,
        deadline: (deadline.label if deadline&.near?),
        category: stay.category.to_s,
        category_url: view.update_category_stay_path(stay),
        composition: view.stay_composition_slots(stay),
        total_cents: stay.total_amount_cents.to_i,
        due_cents: [amount.balance_due_cents, 0].max,
        # Soldé : au moins un encaissement ET plus rien d'exigible.
        settled: amount.paid_cents.positive? && !amount.balance_due_cents.positive?,
        invoice: (invoice(stay) if stay.invoice_expected?)
      }
    end

    def invoice(stay)
      { kind: INVOICE_KINDS.fetch(stay.invoice_status, "off"),
        label: StayDecorator::INVOICE_BADGE_LABELS.fetch(stay.invoice_status, stay.invoice_status_label) }
    end

    # Le trimestre affiché, les quatre de son année (un trimestre sans séjour ne
    # se clique pas) et l'année d'avant et d'après.
    def period(counts)
      number = quarter_number(quarter)
      {
        year: quarter.year,
        previous: address(year: quarter.year - 1),
        next: address(year: quarter.year + 1),
        today: (address(year: nil, quarter: nil) unless quarter == Date.current.beginning_of_quarter),
        quarters: (1..4).map do |index|
          start = Date.new(quarter.year, (index * 3) - 2, 1)
          { label: "#{view.l(start, format: '%B').upcase_first} à #{view.l(start.end_of_quarter, format: '%B')}",
            href: address(quarter: index), current: index == number, count: counts[index].to_i,
            disabled: counts[index].to_i.zero? && index != number }
        end
      }
    end

    def toggles
      [{ label: "Solde à payer", href: address(solde: ("1" unless filter.balance_due?)), on: filter.balance_due? }] +
        Stay::REFERRALS.map do |key, referral|
          on = filter.referral == key
          { label: "Via #{referral[:label]}", href: address(apporteur: (key unless on)), on: on }
        end
    end

    # Chaque lien garde les autres choix ; un choix mis à `nil` s'enlève.
    def address(change)
      view.stays_path({ q: query.presence, year: quarter.year, quarter: quarter_number(quarter), **filter.to_params }.merge(change).compact)
    end

    def quarter_number(date) = ((date.month - 1) / 3) + 1
  end
end
