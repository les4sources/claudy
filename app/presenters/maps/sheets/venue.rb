module Maps
  module Sheets
    # La carte du jour : qui est dans ce gîte ou cette salle au jour choisi. Un
    # tracé peut en représenter plusieurs (la Chevêche sous la Hulotte), une
    # section chacun. En lecture : la fiche séjour édite.
    class Venue < Base
      PEOPLE = { adults: "adulte", children: "enfant", babies: "bébé" }.freeze

      def initialize(record, date:, view:)
        super(record, view: view)
        @date = date
        @occupancy = Maps::DayOccupancy.new(date)
      end

      def to_h
        venues = record.venues
        {
          kind: "venue",
          id: id,
          title: (venues.one? ? venues.first.name : record.display_name) || "Objet sans nom",
          day: view.l(@date, format: "%A %-d %B %Y").sub(" 1 ", " 1er ").upcase_first,
          venues: venues.map { |venue| { name: venue.name, groups: groups(venue), free: nil }.merge(free(venue)) },
          edit_url: view.map_feature_path(record),
          can_edit: can_edit
        }
      end

      private

      def groups(venue)
        if venue.is_a?(Lodging)
          @occupancy.lodging_groups(venue).map { |group| lodging_group(group, venue) }
        else
          @occupancy.space_groups(venue).map { |group| space_group(group) }
        end
      end

      # Libre : ce qui vient ensuite.
      def free(venue)
        return {} if groups(venue).any?

        lodging = venue.is_a?(Lodging)
        upcoming = lodging ? @occupancy.next_lodging_booking(venue) : @occupancy.next_space_booking(venue)
        stay = upcoming&.stay&.decorate
        label = lodging ? "Prochain séjour" : "Prochaine réservation"
        { free: { label: label, name: upcoming && (stay&.display_name || upcoming.name), dates: upcoming && dates(stay, upcoming) } }
      end

      def dates(stay, bookable)
        stay ? stay.date_range : [bookable.from_date, bookable.to_date].uniq.map { |date| day(date) }.join(" → ")
      end

      def lodging_group(group, venue)
        booking = group.booking
        stay = group.stay&.decorate
        people = PEOPLE.filter_map do |attribute, word|
          count = booking.public_send(attribute).to_i
          "#{count} #{word}#{'s' if count > 1}" if count.positive?
        end
        {
          arriving: group.arriving,
          departing: group.departing,
          name: stay&.display_name || booking.name,
          facts: facts(
            "Dates" => [dates(stay, booking), stay&.stay_span_label].compact_blank.join("\n"),
            "Gîte" => (booking.lodging.name if booking.lodging && booking.lodging != venue),
            "Personnes" => people.join(" · ").presence || "—",
            "Séjour" => stay&.composition_summary
          ),
          lists: stay ? stay_lists(stay) : [],
          notes: stay ? stay.internal_notes_entries.pluck(:text) : [],
          **stay_link(stay, view.booking_path(booking))
        }
      end

      def stay_lists(stay)
        activities = stay.activity_lines.map do |line|
          [line[:name], line[:date_range].presence, ("#{line[:participants]} pers." if line[:participants].positive?)].compact.join(" · ")
        end
        parties = stay.object.party_reservations.active.ordered.map { |party| party.summary.presence || "Pizza Party" }
        [{ title: "Activités", items: activities }, { title: "Pizza Party", items: parties }].reject { |list| list[:items].empty? }
      end

      def space_group(group)
        booking = group.space_booking
        stay = group.stay&.decorate
        slots = group.reservations.map { |reservation| reservation.decorate.duration }.compact.uniq
        {
          arriving: false,
          departing: false,
          name: stay&.display_name || booking.name,
          facts: facts("Créneau" => slots.join(", ").upcase_first.presence || "—", "Personnes" => booking.persons),
          event: booking.event && { name: booking.event.name, url: view.event_path(booking.event) },
          lists: [],
          notes: [],
          **stay_link(stay, view.space_booking_path(booking))
        }
      end

      def stay_link(stay, booking_path)
        { stay: stay.present?, url: stay ? view.stay_path(stay.object) : booking_path }
      end

      def facts(pairs) = pairs.filter_map { |label, value| { label: label, value: value.to_s } if value.present? }
    end
  end
end
