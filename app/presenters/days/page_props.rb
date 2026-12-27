module Days
  # La fiche d'un JOUR (`pages/day`) : qui tient quel rôle, la note pour la
  # veille, les gîtes encore libres, qui dort dans chaque chambre et qui occupe
  # chaque espace. Vue d'OCCUPATION, donc `Stay::BLOCKING_STATUSES` (Michael
  # 2026-09-08) : un séjour pré-confirmé tient ses dates.
  class PageProps
    FLOORS = { -1 => "Extérieur", 0 => "Rez-de-chaussée", 1 => "Premier étage", 2 => "Deuxième étage" }.freeze

    def initialize(date:, view:)
      @date = date
      @view = view
    end

    def to_h
      {
        date: date.iso8601,
        title: view.l(date, format: "%A %-d %B %Y").upcase_first,
        today: date == Date.current,
        # Sans le droit d'écrire, la fiche se lit et rien ne s'y change.
        editable: view.section_writable?(:full),
        roles: roles,
        note: note,
        lodgings: Lodging.order(:id).map { |lodging| { id: lodging.id, name: lodging.name, free: lodging.available_on?(date) } },
        floors: floors,
        spaces: Space.order(:id).map { |space| { id: space.id, name: space.name, detail: nil, photo_url: nil, taken: space_uses.fetch(space.id, []) } },
        urls: { previous: view.day_details_path(date: (date - 1).iso8601), next: view.day_details_path(date: (date + 1).iso8601),
                today: view.day_details_path(date: Date.current.iso8601), agenda: view.root_path(jour: date.iso8601),
                roles: view.human_roles_path }
      }
    end

    private

    attr_reader :date, :view

    # Seuls les membres dont la gestion des rôles est activée, et par rôle ceux
    # de son équipe.
    def roles
      members = Human.roles_enabled.to_a
      taken = HumanRole.where(date: date).to_a
      Role.order(:id).map do |role|
        team = members.select { |human| Array(role.role_team).include?(human.id.to_s) }
        {
          id: role.id,
          name: role.name,
          people: team.map do |human|
            held = taken.find { |human_role| human_role.role_id == role.id && human_role.human_id == human.id }
            { id: human.id, person: AvatarProps.for(human), state: held&.status, phone: held&.phone_holder? || false }
          end
        }
      end
    end

    def note
      note = WatchmanNote.find_by(date: date)
      {
        html: note && ActionText::Content.new(note.note).to_s,
        source: note&.note.to_s,
        url: note ? view.watchman_note_path(note) : view.watchman_notes_path,
        saved: note.present?,
        editor: { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") }
      }
    end

    def floors
      Room.order(:level, :id).group_by(&:level).map do |level, rooms|
        { label: FLOORS.fetch(level, "Autres chambres"),
          rooms: rooms.map do |room|
            { id: room.id, name: room.name, detail: room.description.presence, photo_url: photo(room), taken: room_uses.fetch(room.id, []) }
          end }
      end
    end

    def photo(room) = (view.vite_asset_path("images/rooms/#{room.code}.jpg") if room.code.present?)

    def room_uses
      @room_uses ||= Reservation.includes(booking: :stay).where(date: date, booking: { status: Stay::BLOCKING_STATUSES })
                                .group_by(&:room_id).transform_values { |list| list.map { |reservation| use(reservation.booking, people(reservation.booking)) } }
    end

    def space_uses
      @space_uses ||= SpaceReservation.includes(space_booking: %i[stay space_reservations]).where(date: date, space_booking: { status: Stay::BLOCKING_STATUSES })
                                      .group_by(&:space_id).transform_values do |list|
        list.map { |reservation| use(reservation.space_booking, reservation.space_booking.decorate.duration) }
      end
    end

    # Un séjour vivant ouvre sa fiche ; sans lui, la vieille réservation (issue #99).
    def use(record, detail)
      stay = record.stay
      { name: record.group_name.presence || record.name, detail: detail, stay: stay.present?,
        url: (stay ? view.stay_path(stay) : view.polymorphic_path(record) if view.section_readable?(:full)),
        payment: Bookings::BaseProps.payment(record) }
    end

    def people(booking)
      [[booking.adults, "adulte"], [booking.children, "enfant"], [booking.babies, "bébé"]]
        .filter_map { |number, noun| "#{number} #{noun}#{'s' if number > 1}" if number.to_i.positive? }.join(", ").presence
    end
  end
end
