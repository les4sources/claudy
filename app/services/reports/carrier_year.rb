module Reports
  # L'année des porteurs d'activité (Michael, 2026-12-17) : ce que la maison
  # leur doit ET ce qui a déjà été relevé, sur une année civile. C'est du
  # reporting : `Finance::CarrierStatementsController` reste l'outil qui génère,
  # émet et paie les relevés ; cet écran ne fait que lire.
  #
  # UNE PRESTATION, UN ÉTAT. Chaque prestation de l'année tombe dans un seul
  # des cinq états, du plus avancé au moins avancé :
  #
  # - `paid`       : sur un relevé payé ;
  # - `issued`     : sur un relevé émis, pas encore (entièrement) payé ;
  #   Un relevé « Déjà facturé » suit sa facture : payé quand elle l'est ;
  # - `draft`      : sur un relevé brouillon, pas encore émis ;
  # - `pending`    : tenue, rémunérée, jamais mise sur un relevé — exactement ce
  #                  que propose `CarrierStatements::Selection` ;
  # - `to_confirm` : confirmée, passée, mais personne n'a encore dit si elle a
  #                  eu lieu (« À confirmer »). Pas encore due : à côté du total.
  #
  # Ce qui est DÛ = émis + brouillon + pas encore relevé. Le total de l'année
  # = dû + payé ; les tenues à confirmer restent hors total.
  #
  # LA DATE est celle de la prestation (`occurred_on` de la ligne, figée à la
  # génération, sinon le créneau), jamais celle du relevé : un relevé à cheval
  # sur deux années se partage entre elles.
  #
  # LE MONTANT d'une prestation relevée est celui de sa ligne (figé, corrigé le
  # cas échéant) ; celui d'une prestation pas encore relevée est la
  # rémunération figée sur la réservation. Sans montant = compté à part
  # (`missing_fee`), jamais comme zéro silencieux.
  #
  # Les REPAS (`Kitchen::CookShare`) suivent les mêmes états, sauf `to_confirm` :
  # un service passé est servi. Montants hors TVA, ce que la personne touche.
  class CarrierYear
    STATES = %w[paid issued draft pending to_confirm].freeze
    OWED_STATES = %w[issued draft pending].freeze
    COUNTED_STATES = %w[paid issued draft pending].freeze

    Item = Struct.new(:carrier_id, :date, :label, :fee_cents, :state, :statement, :booking_id, :meal_order_id, keyword_init: true)

    # Les montants d'un groupe de prestations, par état.
    class Sums
      attr_reader :items

      def initialize(items)
        @items = items
      end

      def cents(state) = items.select { |item| item.state == state }.sum { |item| item.fee_cents.to_i }

      def count(state) = items.count { |item| item.state == state }

      def owed_cents = OWED_STATES.sum { |state| cents(state) }

      def total_cents = COUNTED_STATES.sum { |state| cents(state) }

      def reported_cents = cents("paid") + cents("issued") + cents("draft")

      def prestations = items.count { |item| COUNTED_STATES.include?(item.state) }

      def missing_fee = items.count { |item| item.fee_cents.nil? }

      def any? = items.any?
    end

    Row = Struct.new(:human, :items, keyword_init: true) do
      def sums = @sums ||= Sums.new(items)

      def statements
        items.filter_map(&:statement).uniq.sort_by { |statement| [statement.period_from, statement.id] }
      end

      def unreported = items.select { |item| item.statement.nil? }.sort_by { |item| [item.date || Date.new(0), item.booking_id || item.meal_order_id] }

      # Le relevé de ce porteur à cette date, pour une prestation de l'année.
      def statement_items(statement) = items.select { |item| item.statement == statement }
    end

    attr_reader :year

    def initialize(year:, today: Date.current)
      @year = year.to_i
      @today = today
    end

    def year_range = Date.new(year, 1, 1)..Date.new(year, 12, 31)

    def items = @items ||= reported_items + pending_items + pending_meals + to_confirm_items

    def totals = @totals ||= Sums.new(items)

    # Un porteur par ligne, celui à qui l'on doit le plus d'abord, puis celui
    # qui a le plus reçu (à égalité : le nom).
    def rows
      @rows ||= items.group_by(&:carrier_id).map do |carrier_id, group|
        Row.new(human: humans_by_id[carrier_id], items: group)
      end.sort_by { |row| [-row.sums.owed_cents, -row.sums.total_cents, row.human&.name.to_s] }
    end

    # Douze mois, dans l'ordre, même vides : un mois sans prestation se voit.
    def by_month
      @by_month ||= begin
        grouped = items.group_by { |item| item.date&.month }
        (1..12).index_with { |month| Sums.new(grouped.fetch(month, [])) }
      end
    end

    def any? = items.any?

    def self.statement_state(statement)
      return statement.status unless statement.invoiced?

      statement.purchase_invoice.paid? ? "paid" : "issued"
    end

    private

    attr_reader :today

    # Les prestations déjà mises sur un relevé (non supprimé : la jointure suit
    # le `default_scope` de soft-deletion du relevé).
    def reported_items
      CarrierStatementLine.joins(:carrier_statement)
                          .left_joins(experience_booking: :experience_availability)
                          .where("COALESCE(carrier_statement_lines.occurred_on, experience_availabilities.available_on) BETWEEN ? AND ?",
                                 year_range.first, year_range.last)
                          .includes({ carrier_statement: :purchase_invoice }, experience_booking: { experience_availability: :experience })
                          .map { |line| reported_item(line) }
    end

    def reported_item(line)
      statement = line.carrier_statement
      Item.new(
        carrier_id: statement.human_id,
        date: line.occurred_on || line.experience_booking&.experience_availability&.available_on,
        label: line.label.presence || line.experience_booking&.experience&.name.to_s,
        fee_cents: line.fee_cents,
        state: self.class.statement_state(statement),
        statement: statement,
        booking_id: line.experience_booking_id,
        meal_order_id: line.meal_order_id
      )
    end

    # Tenues, jamais relevées : la même règle que `CarrierStatements::Selection`
    # (une prestation à 0 € a été retirée d'un relevé, elle n'est plus due).
    def pending_items
      carrier_scope(ExperienceBooking.held)
        .where.not(id: CarrierStatementLine.activities.joins(:carrier_statement).select(:experience_booking_id))
        .where("experience_bookings.carrier_fee_cents IS NULL OR experience_bookings.carrier_fee_cents <> 0")
        .map { |booking| booking_item(booking, "pending") }
    end

    def pending_meals
      Kitchen::CookShare.served.where(date: year_range)
                        .where.not(id: CarrierStatementLine.meals.joins(:carrier_statement).select(:meal_order_id))
                        .includes(:responsible_human, stay: :customer).filter_map do |order|
        fee = order.cook_fee_effective_cents
        next unless fee.positive?

        Item.new(carrier_id: order.responsible_human_id, date: order.date, label: CarrierStatements::Generate.meal_label(order),
                 fee_cents: fee, state: "pending", meal_order_id: order.id)
      end
    end

    # Confirmées et passées, sans verdict : elles deviendront dues si elles ont
    # eu lieu. Le séjour annulé les emporte, comme dans le reporting des activités.
    def to_confirm_items
      carrier_scope(ExperienceBooking.confirmed.where(outcome: [nil, ""]))
        .joins(:stay)
        .where("stays.status IS NULL OR stays.status NOT IN (?)", Stay::CANCELED_STATUSES)
        .where(experience_availabilities: { available_on: ...today })
        .map { |booking| booking_item(booking, "to_confirm") }
    end

    def carrier_scope(scope)
      scope.joins(experience_availability: :experience)
           .where(experience_availabilities: { available_on: year_range })
           .where("COALESCE(experience_bookings.performed_by_id, experiences.human_id) IS NOT NULL")
           .includes(experience_availability: :experience)
    end

    def booking_item(booking, state)
      Item.new(
        carrier_id: booking.performed_by_id || booking.experience_availability.experience.human_id,
        date: booking.experience_availability.available_on,
        label: booking.experience_availability.experience.name,
        fee_cents: booking.carrier_fee_cents,
        state: state,
        statement: nil,
        booking_id: booking.id
      )
    end

    # Un porteur passé inactif garde son année : son historique compte.
    def humans_by_id
      @humans_by_id ||= Human.including_inactive.includes(:carrier_payee)
                             .where(id: items.map(&:carrier_id).uniq).index_by(&:id)
    end
  end
end
