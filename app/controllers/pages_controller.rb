class PagesController < InertiaController
  access_section :calendar, only: %i[calendar today day]
  access_section :everyone, only: :dashboard

  # L'agenda du Pôle Accueil : les séjours. Celui des Sourciers (rassemblements
  # et cycles) a sa propre page depuis le 2026-11-29 (`SourciersAgendaController`) ;
  # l'ancienne adresse `/?view=organisation` y mène.
  def calendar
    return redirect_to(sourciers_agenda_path(request.query_parameters.except("view"))) if params[:view] == "organisation"

    set_dates
    agenda_window
    load_occupation
    render_agenda
  end

  # « Aujourd'hui » (redesign, Michael 2026-10-24) : la journée du domaine en
  # une page — qui arrive, qui part, ce que la cuisine prépare, ce qui attend une
  # réponse. L'occupation est chargée sur HIER et aujourd'hui : un séjour qui
  # part ce matin a passé sa dernière nuit hier (`Calendar::TodayStayCards`).
  def today
    @date = Date.current
    @first = (@date - 1).beginning_of_day
    @last = @date.end_of_day
    load_occupation
    cards = Calendar::TodayStayCards.new(
      date: @date,
      grouped_reservations: @grouped_reservations,
      grouped_space_reservations: @grouped_space_reservations,
      grouped_camping_bookings: @grouped_camping_bookings,
      grouped_van_bookings: @grouped_van_bookings,
      grouped_hamac_bookings: @grouped_hamac_bookings,
      grouped_bare_stays: @grouped_bare_stays
    )
    board = Today::Board.new(date: @date, user: current_user, cards: cards, events: @events,
                             full_access: section_readable?(:full))
    render inertia: Today::PageProps.new(board: board, view: helpers).to_h
  end

  # Fil d'activité récente — page dédiée (2026-07-20, sortie du bas du
  # calendrier).
  def recent_activity
    activities = PublicActivity::Activity.where("created_at > ?", 14.days.ago).order(created_at: :desc)
    render inertia: { days: RecentActivity::Feed.new(activities: activities, view: helpers).days }
  end

  # Fiche du JOUR : rôles, note pour la veille, gîtes, chambres et espaces.
  def day
    @home_view = true
    date = Date.iso8601(params[:date].to_s)
    render inertia: Days::PageProps.new(date: date, view: helpers).to_h
  rescue Date::Error
    redirect_to day_details_path(date: Date.current.iso8601)
  end

  # Tableau de bord d'UN MEMBRE (issue #323). Réunion Pôle Accueil × Cuisine du
  # 2026-09-11 : « je ne me souviens jamais d'avoir eu cette demande » — il
  # manquait un endroit où une personne voit ce qui la concerne, elle, sans
  # filtrer la page Cuisine.
  #
  # Les comptes Claudy sont PARTAGÉS (décision Michael) : la page porte donc un
  # sélecteur de membre, et `human_id` désigne qui on regarde. Un compte
  # cloisonné sur ses activités (`restricted_to_experiences`) n'atteint jamais
  # cette action : `BaseController#restrict_experience_carriers` le renvoie sur
  # son planning.
  def dashboard
    @projects_view = true
    human = dashboard_human
    work = human && Dashboards::Work.new(human: human, user: current_user)
    render inertia: Dashboards::PageProps.new(view: helpers, user: current_user, human: human).to_h(work)
  end

  private

  # --- Tableau de bord d'un membre (issue #323) -----------------------------

  # Le membre affiché. `human_id` d'abord — le sélecteur permet de regarder la
  # vue de n'importe qui depuis n'importe quel compte partagé — puis le membre du
  # compte connecté. `nil` est un état LÉGITIME (compte non rattaché, ou id
  # inconnu) : la vue montre alors le sélecteur seul, jamais une erreur.
  def dashboard_human
    requested = params[:human_id].presence
    return Human.find_by(id: requested) if requested

    current_user&.human
  end

  # Étale une collection de réservables « capacité globale » (camping / van), qui
  # ne portent QUE des dates [from_date, to_date), en un hash { jour => [records] }
  # borné à la fenêtre visible du calendrier. Une nuit `d` est couverte si
  # `from_date <= d < to_date` (même convention que `GlobalCapacityBookable`).
  def nights_grouped_by_day(records)
    window_start = @first.to_date
    window_end   = @last.to_date
    grouped = {}
    records.each do |record|
      next unless record.from_date && record.to_date
      (record.from_date...record.to_date).each do |night|
        next unless night >= window_start && night <= window_end
        (grouped[night] ||= []) << record
      end
    end
    grouped
  end

  # Jours où dessiner un séjour sans réservable : ses nuits [arrivée, départ),
  # ou son unique jour quand il arrive et repart le même jour.
  def stay_days_grouped_by_day(stays)
    window = @first.to_date..@last.to_date
    grouped = {}
    stays.each do |stay|
      days = stay.departure_date > stay.arrival_date ? (stay.arrival_date...stay.departure_date) : [stay.arrival_date]
      days.each do |day|
        (grouped[day] ||= []) << stay if window.cover?(day)
      end
    end
    grouped
  end

  # L'occupation du domaine sur la fenêtre [@first, @last] : séjours, espaces,
  # camping, van, hamacs, coworking, événements. Partagée par l'agenda et par
  # l'écran « Aujourd'hui » (redesign, 2026-10-24), qui la lit sur hier et
  # aujourd'hui pour retrouver les départs du jour.
  def load_occupation
    @events = EventDecorator.decorate_collection(
      Event.all
        .includes(:event_category)
        .between_times(@first, @last)
    )
    # group space reservations by day
    # Le calendrier bascule sur les SÉJOURS (epic #66, Phase 4) : on précharge
    # `space_booking.stay` (via `stay_item`, has_one through) pour colorer et
    # regrouper les occupations par `stay_id` sans requête N+1. Les
    # `stay_items` et leurs réservables viennent avec : le titre du bloc est
    # `StayDecorator#display_name`, qui les relit sur un séjour rattaché au
    # client FOURRE-TOUT pour retrouver le nom de la réservation d'origine.
    @space_reservations = SpaceReservation.all
      .includes(:space_booking)
      .preload(:space, space_booking: [:event, :space_reservations, { stay: [:customer, { stay_items: :bookable }] }])
      .where.not(space_booking: { status: ["declined", "canceled"] })
      .between_times(@first, @last, field: :date)
    @grouped_space_reservations = @space_reservations.to_a.group_by { |sr| sr.date }
    # group reservations by day (préchargement du séjour porteur, cf. supra)
    @reservations = Reservation.all
      .includes(:booking)
      .preload(:room, booking: [:lodging, :reservations, { stay: [:customer, { stay_items: :bookable }] }])
      .where.not(booking: { status: ["declined", "canceled"] })
      .between_times(@first, @last, field: :date)
    @grouped_reservations = @reservations.to_a.group_by { |r| r.date }
    # Camping / van (epic #66, Phase 3–4) — capacité globale, aucune réservation
    # jour par jour : on étale la fenêtre [from, to) en nuits, groupées par jour,
    # pour un bloc agrégé (« Camping » / « Van ») par nuit occupée, coloré par
    # séjour. Préchargement du séjour (anti-N+1).
    @grouped_camping_bookings = nights_grouped_by_day(
      CampingBooking
        .includes(stay: [:customer, { stay_items: :bookable }])
        .where.not(status: ["declined", "canceled"])
        .where("from_date < ? AND to_date > ?", @last.to_date, @first.to_date)
    )
    # Séjours « activité seule » (Michael, 2026-10-13) : un séjour sans
    # hébergement, espace, camping, van ni hamac (un atelier pizza pour un
    # groupe venu à la journée) n'avait aucun réservable à dessiner et
    # n'apparaissait donc jamais au calendrier. On l'y pose au jour de son
    # activité. Un séjour qui a déjà un réservable garde son bloc habituel :
    # ses activités n'y ajoutent rien.
    @grouped_activity_only_bookings = ExperienceBooking.active.with_visible_stay
      .joins(:experience_availability)
      .where(experience_availabilities: { available_on: @first.to_date..@last.to_date })
      .where.not(stays: { status: "canceled" })
      .where.not(stay_id: StayItem.select(:stay_id))
      .preload(:stay, experience_availability: :experience)
      .to_a
      .group_by { |experience_booking| experience_booking.experience_availability.available_on }
    # Séjours SANS rien de dessinable (Michael, 2026-10-23) : le séjour vide
    # (PR #544, client + dates) et le séjour qui n'a que des repas, du linge
    # ou une Pizza Party. Aucun réservable ni activité active : il n'avait
    # donc aucun bloc. On le pose sur ses propres dates, nuits [arrivée,
    # départ) comme un hébergement, ou sur son seul jour s'il tient en une
    # journée.
    @grouped_bare_stays = stay_days_grouped_by_day(
      Stay
        .where.not(status: Stay::CANCELED_STATUSES)
        .where.not(arrival_date: nil).where.not(departure_date: nil)
        .where("arrival_date <= ? AND departure_date >= ?", @last.to_date, @first.to_date)
        .where.not(id: StayItem.select(:stay_id))
        .where.not(id: ExperienceBooking.active.select(:stay_id))
        .preload(:customer, :meal_orders)
    )
    # Coworking (epic #126, Phase 1) — domaine INDÉPENDANT des séjours : un
    # bloc agrégé par jour (« 💻 Coworking N/3 »), jamais rattaché à un stay
    # et donc jamais sélectionnable par le mode fusion.
    @grouped_coworking_reservations = CoworkingReservation
      .includes(:customer)
      .between(@first.to_date, @last.to_date)
      .to_a
      .group_by(&:date)
    @grouped_van_bookings = nights_grouped_by_day(
      VanBooking
        .includes(stay: [:customer, { stay_items: :bookable }])
        .where.not(status: ["declined", "canceled"])
        .where("from_date < ? AND to_date > ?", @last.to_date, @first.to_date)
    )
    # Hamacs (issue #138) — même étalement par nuit que camping/van : ils
    # comptent dans le bloc du séjour (chip 🛌) et dans la nuitée (💤).
    @grouped_hamac_bookings = nights_grouped_by_day(
      HamacBooking
        .includes(stay: [:customer, { stay_items: :bookable }])
        .where.not(status: ["declined", "canceled"])
        .where("from_date < ? AND to_date > ?", @last.to_date, @first.to_date)
    )
  end

  # --- Agenda en rubans (nouvelle interface, Michael 2026-10-24) --------------

  # Le jour ouvert dans le panneau (et en tête de la liste du téléphone) :
  # `jour`, sinon aujourd'hui quand il tombe dans le mois affiché, sinon le 1er.
  # La fenêtre chargée s'étend pour couvrir la veille de ce jour et la semaine
  # qui le suit : la liste du téléphone en lit sept.
  def agenda_window
    requested = Date.parse(params[:jour]) if params[:jour].present?
    @date = requested if requested && params[:date].blank?
    month = @date.beginning_of_month
    shown = month.beginning_of_week..month.end_of_month.end_of_week
    @agenda_date =
      if requested && shown.cover?(requested) then requested
      elsif Date.current.beginning_of_month == month then Date.current
      else month
      end
    @first = [month.beginning_of_day - 7.days, (@agenda_date - 1).beginning_of_day].min
    @last = [month.end_of_month.end_of_day + 7.days, (@agenda_date + 7).end_of_day].max
  rescue Date::Error
    @agenda_date = @date
  end

  def render_agenda
    SyncAirbnbJob.request!
    sources = {
      grouped_reservations: @grouped_reservations,
      grouped_space_reservations: @grouped_space_reservations,
      grouped_camping_bookings: @grouped_camping_bookings,
      grouped_van_bookings: @grouped_van_bookings,
      grouped_hamac_bookings: @grouped_hamac_bookings,
      grouped_activity_only_bookings: @grouped_activity_only_bookings,
      grouped_bare_stays: @grouped_bare_stays,
      grouped_coworking_reservations: @grouped_coworking_reservations
    }
    # Les repas SANS séjour ont leur propre bande ; ceux d'un séjour vivent
    # dans la sienne.
    meals = MealOrder.where(stay_id: nil, date: @first.to_date..@last.to_date).where.not(status: "cancelled").to_a
    agenda = Agenda::Month.new(month: @date, sources: sources, events: @events, meals: meals)
    day_for = lambda do |date|
      Agenda::Day.new(date: date, sources: sources, events: @events, user: current_user,
                      full_access: section_readable?(:full))
    end
    airbnb = Agenda::AirbnbLine.new(first: agenda.first_day, last: agenda.last_day)
    render inertia: Agenda::PageProps.new(agenda: agenda, airbnb: airbnb, selected: @agenda_date, day_for: day_for, view: helpers,
                                          opened: params[:jour].present?, merge: -> { agenda_merge }).to_h
  end

  # Les adresses de la fusion de séjours ; nil = lecture seule.
  def agenda_merge
    return unless section_writable?(:full)

    { setup: merge_setup_stays_path, preview: merge_preview_stays_path, commit: merge_stays_path }
  end

  def set_dates
    # get the date from params if there is one - for display AND to limit our query
    @date = params[:date] ? Date.parse(params[:date]) : Date.current
    @first = @date.beginning_of_month.beginning_of_day - 7.days
    @last = @date.end_of_month.end_of_day + 7.days
    # @dates = (@date.beginning_of_month..@date.end_of_month).map(&:to_date)
  end
end
