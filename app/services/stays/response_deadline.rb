module Stays
  # « Nous confirmions sous 72h ouvrées » : la promesse du formulaire des mises
  # au vert, et le moment où Malau doit s'y mettre (Michael, 2026-12-22).
  #
  # 72h ouvrées = trois jours ouvrés après la demande, à la même heure. Une
  # demande arrivée un week-end ou un jour férié compte dès le jour ouvré
  # suivant, 0h. Ne concerne que les mises au vert et les stages demandés en ligne
  # et encore en attente ; ailleurs, `for` rend nil.
  class ResponseDeadline
    WORKING_DAYS = 3
    # Les mises au vert, puis les stages et formations (Michael, 2026-12-26).
    CATEGORIES = %w[retreat workshop_retreat].freeze
    # On prévient quand il reste un jour ouvré ou moins.
    WARNING_DAYS = 1

    def self.for(stay)
      new(stay.created_at) if stay.status == "pending" && CATEGORIES.include?(stay.category) && stay.source == "reservation"
    end

    # Demandes en attente dont l'échéance approche ou est passée, la plus
    # urgente d'abord : [[séjour, échéance]].
    def self.urgent(scope = Stay.all, now: Time.current)
      scope.where(status: "pending", category: CATEGORIES, source: "reservation").order(:created_at)
           .filter_map { |stay| [stay, new(stay.created_at)] if new(stay.created_at).near?(now) }
    end

    def initialize(requested_at)
      @start = requested_at.in_time_zone
      @start = @start.next_day.beginning_of_day until working?(@start)
    end

    def due_at = advance(WORKING_DAYS)

    def near?(now = Time.current) = now >= advance(WORKING_DAYS - WARNING_DAYS)

    def overdue?(now = Time.current) = now > due_at

    # « Réponse promise avant le jeudi 24 décembre à 14h05 »
    def label(now = Time.current)
      date = I18n.l(due_at, format: "%A %-d %B à %-Hh%M").sub(/h00\z/, "h")
      overdue?(now) ? "Réponse promise pour le #{date}, délai dépassé" : "Réponse promise avant le #{date}"
    end

    private

    def advance(days)
      time = @start
      days.times { time = time.next_day; time = time.next_day until working?(time) }
      time
    end

    def working?(time) = BelgianHolidays.working_day?(time.to_date)
  end
end
