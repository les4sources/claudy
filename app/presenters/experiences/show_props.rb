module Experiences
  # La fiche d'une activité (`experiences/show`) : ce qu'elle est, sa place sur
  # le site, ses prochaines réservations et la grille mensuelle de ses créneaux.
  # `restricted` : un porteur externe, qui ne publie pas et ne pose rien dans le passé.
  class ShowProps
    def initialize(experience:, month:, restricted:, can_edit:, view:)
      @experience = ExperienceDecorator.new(experience)
      @calendar = MonthCalendar.new(experience: experience, month: month)
      @restricted = restricted
      @can_edit = can_edit
      @view = view
    end

    def to_h
      {
        name: experience.name,
        photo_url: (experience.photo_url(:public) if experience.photo?),
        price: Pricing::ExperienceLine.rate_label(experience),
        participants: experience.participants,
        duration: duration,
        team: experience.team&.name,
        pay: pay,
        summary: experience.summary.presence,
        description_html: (experience.description.to_s if experience.description.present?),
        site: site,
        bookings: upcoming_bookings.map { |booking| booking_row(booking) },
        carriers: experience.carrier_people.map { |human| AvatarProps.for(human).merge(summary: human.summary.presence) },
        calendar: calendar_props,
        can_edit: can_edit,
        urls: { index: view.experiences_path, edit: view.edit_experience_path(experience), destroy: view.experience_path(experience) }
      }
    end

    private

    attr_reader :experience, :calendar, :restricted, :can_edit, :view

    def duration
      hours = experience.duration_hours
      return hours if experience.duration.blank?

      hours ? "#{experience.duration} (#{hours})" : experience.duration
    end

    # Le tarif effectif est celui qui se fige sur chaque réservation confirmée.
    def pay
      { hourly_cents: experience.effective_carrier_hourly_cents, own_rate: experience.carrier_rate_overridden?,
        fee_cents: experience.carrier_fee_cents_on, hours: experience.duration_hours }
    end

    def site
      {
        published_on: (view.l(experience.published_at.to_date, format: "%-d %B %Y") if experience.published?),
        path: experience.published? ? experience.public_path : "/catalogue/#{experience.suggested_slug}",
        url: ("#{Publishable::SITE_URL}#{experience.public_path}" if experience.published?),
        visits: (visits if experience.published?),
        stats_url: (view.site_stats_path if experience.published? && !restricted),
        publish_url: (view.publish_experience_path(experience) if publishable? && !experience.published?),
        unpublish_url: (view.unpublish_experience_path(experience) if publishable? && experience.published?)
      }
    end

    # Un porteur restreint voit l'état mais ne publie pas : l'équipe décide du catalogue.
    def publishable? = can_edit && !restricted

    def visits
      summary = SiteStats::PageSummary.new(experience.public_path)
      return unless summary.any?

      { recent: summary.recent_visits, days: SiteStats::PageSummary::RECENT_DAYS, total: summary.total_visits,
        since: view.l(summary.tracked_since, format: "%-d %B %Y"), clicks: summary.recent_clicks,
        submissions: summary.recent_submissions }
    end

    def upcoming_bookings
      ExperienceBooking.active
                       .joins(:experience_availability)
                       .where(experience_availabilities: { experience_id: experience.id })
                       .where("experience_availabilities.available_on >= ?", Date.current)
                       .includes(:experience_availability, stay: :customer)
                       .order("experience_availabilities.available_on ASC, experience_availabilities.starts_at ASC")
    end

    def booking_row(booking)
      slot = booking.experience_availability
      {
        id: booking.id,
        date: view.l(slot.available_on, format: "%-d %B %Y"),
        time: slot.time_label,
        participants: booking.participants,
        client: booking.stay && (booking.stay.customer&.name.presence || "Séjour ##{booking.stay_id}"),
        url: view.experience_booking_path(booking),
        status: ExperienceBookings::StatusProps.for(booking)
      }
    end

    # Une colonne par jour, une ligne par heure de début. Chaque case est
    # `free` (on peut y poser un créneau), `taken` ou `past` (verrouillée).
    def calendar_props
      navigation = MonthNavigation.new(calendar.month_start, view: view) { |params| view.experience_path(experience, params) }
      {
        **navigation.to_h,
        block_hours: (experience.duration_hours if calendar.configured?),
        days: calendar.days.map { |day| MonthNavigation.day(day, view: view) },
        rows: calendar.slot_starts.map do |minutes|
          { time: calendar.format_minutes(minutes), label: hour_label(minutes),
            cells: calendar.days.map { |day| cell(day, minutes) } }
        end,
        create_url: view.experience_experience_availabilities_path(experience, month: calendar.month_param)
      }
    end

    def hour_label(minutes) = ExperienceAvailability.new(starts_at: calendar.format_minutes(minutes)).time_label

    def cell(day, minutes)
      if (availability = calendar.availability_at(day, minutes))
        { state: "taken", booked: availability.booked_participants,
          url: view.experience_experience_availability_path(experience, availability, month: calendar.month_param) }
      else
        { state: restricted && day < Date.current ? "past" : "free" }
      end
    end
  end
end
