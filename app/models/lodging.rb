# == Schema Information
#
# Table name: lodgings
#
#  id                      :bigint           not null, primary key
#  airbnb_checked_at       :datetime
#  airbnb_ical_url         :string
#  airbnb_sync_error       :string
#  airbnb_synced_at        :datetime
#  available_for_bookings  :boolean
#  deleted_at              :datetime
#  description             :text
#  name                    :string
#  party_hall_availability :boolean
#  price_night_cents       :integer          default(0), not null
#  show_on_reports         :boolean          default(TRUE)
#  summary                 :string
#  weekend_discount_cents  :integer          default(0), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
class Lodging < ApplicationRecord
  has_many :lodging_rooms
  has_many :rooms, through: :lodging_rooms
  has_many :bookings
  has_many :unavailabilities

  # Self-referential composition (Le Grand-Duc = La Hulotte + La Chevêche).
  # A composite lodging is made of component lodgings; reserving the composite
  # makes its components unavailable and vice-versa — derived on the fly, never
  # stored, never mirrored into a duplicate reservation (decision §11.4 / AC-51).
  has_many :lodging_compositions,
           foreign_key: :composite_lodging_id,
           class_name: "LodgingComposition",
           dependent: :destroy
  has_many :composed_of_lodgings,
           through: :lodging_compositions,
           source: :component_lodging
  has_many :component_memberships,
           foreign_key: :component_lodging_id,
           class_name: "LodgingComposition",
           dependent: :destroy
  has_many :part_of_lodgings,
           through: :component_memberships,
           source: :composite_lodging

  # Ce qu'Airbnb annonce pour cet hébergement (`Airbnb::SyncLodging`).
  has_many :airbnb_reservations, dependent: :delete_all

  normalizes :airbnb_ical_url, with: ->(url) { url.strip.presence }
  validate :airbnb_ical_url_from_airbnb, if: :airbnb_ical_url_changed?

  # Un autre lien : ce qu'on savait de l'ancien ne vaut plus.
  before_save if: :airbnb_ical_url_changed? do
    assign_attributes(airbnb_checked_at: nil, airbnb_synced_at: nil, airbnb_sync_error: nil)
  end

  scope :on_airbnb, -> { where.not(airbnb_ical_url: nil) }

  monetize :price_night_cents

  has_soft_deletion default_scope: true

  # Nombre de chambres annoncé au client — la mezzanine n'en est pas une
  # (cf. Room#mezzanine?). `rooms` reste la vérité pour la disponibilité.
  def bedrooms_count
    rooms.reject(&:mezzanine?).size
  end

  def composite?
    composed_of_lodgings.any?
  end

  def component?
    part_of_lodgings.any?
  end

  # Availability that accounts for the composition. The composite (Grand-Duc) and
  # its components (Hulotte, Chevêche) SHARE their physical rooms — Grand-Duc owns
  # the union of the component rooms (e.g. Chevêche=1,2 · Hulotte=3-7 · Grand-Duc=
  # 1-7). Because the rooms are shared, occupancy already propagates through the
  # room reservations themselves: booking Chevêche occupies rooms 1-2, which makes
  # Grand-Duc (1-7) unavailable, while leaving Hulotte (3-7) free. So checking this
  # lodging's own rooms is sufficient and correct for every composition case.
  #
  # The previous implementation ALSO vetoed via every entangled lodging's own
  # rooms, which double-counted the shared rooms: booking only Chevêche then
  # wrongly blocked Hulotte (Grand-Duc, sharing room 1, vetoed it). That broke
  # editing a Hulotte booking when the Chevêche was booked on the same dates.
  def available_between?(from_date, to_date)
    self_available_between?(from_date, to_date)
  end

  def available_on?(date)
    available_between?(date, date)
  end

  # Availability of THIS lodging's own rooms only (legacy behaviour, composition
  # blind). Kept public so the composition logic and any caller that explicitly
  # wants the physical-unit answer can reach it; behaviour for non-composed
  # lodgings is identical to the previous available_between?/available_on?.
  #
  # CONTRAT DE DATES (issue #94). `(from_date, to_date)` décrit une FENÊTRE DE
  # SÉJOUR `[from_date, to_date)` : arrivée le jour `from_date`, départ le jour
  # `to_date` — le jour de départ n'est PAS occupé. L'occupation est portée par
  # des `Reservation` NUITÉES : un séjour occupe les nuits `from_date..(to_date-1)`.
  # On interroge donc les `Reservation` sur cet intervalle de NUITS (borne haute
  # EXCLUANT le jour de départ) — sinon un enchaînement dos-à-dos (départ le jour J,
  # arrivée d'un autre séjour le même jour J) serait faussement refusé.
  #
  # Garde-fou ANTI-SURBOOKING : `available_on?(d)` appelle `(d, d)` pour demander
  # « la NUIT d est-elle libre ? ». Une borne haute naïve `to_date - 1` donnerait
  # ici un intervalle VIDE (`d..d-1`) → « toujours disponible » → surbooking
  # silencieux. Le `max` avec `from_date` ramène l'appel nuit-unique `(d, d)` à la
  # nuit `d`, tout en gardant la sémantique de fenêtre quand `to_date > from_date`.
  #
  # Les `Unavailability` (indispos posées à la main) gardent leur sémantique de
  # JOURNÉES PLEINES : `from_date..to_date` INCLUSIF — volontairement différente
  # des nuits (une indispo posée sur le jour de départ d'une fenêtre bloque).
  #
  # STATUTS BLOQUANTS (Michael 2026-09-08) : `Stay::BLOCKING_STATUSES`, soit
  # `confirmed` ET `pre_confirmed`. Une demande pré-confirmée tient ses dates
  # jusqu'à confirmation, refus ou annulation — sans quoi deux demandes se
  # pré-confirmaient sur le même gîte aux mêmes dates.
  def self_available_between?(from_date, to_date)
    last_night = [to_date - 1, from_date].max
    Reservation.includes(:booking)
               .where(
                 date: from_date..last_night,
                 room: rooms.pluck(:id),
                 booking: { status: Stay::BLOCKING_STATUSES }
               ).none? && unavailabilities.where(date: from_date..to_date).none?
  end

  def self_available_on?(date)
    self_available_between?(date, date)
  end

  # Disponibilité d'un SOUS-ENSEMBLE de chambres de ce gîte (epic #81, Phase 5 —
  # chambres seules). Mêmes sémantiques de dates (inclusives) et d'indisponibilité
  # que `self_available_between?`, mais bornées aux chambres passées plutôt qu'à
  # l'ensemble du gîte. Comme l'occupation est portée par les Reservation de
  # chambres, ceci suffit à rendre le veto symétrique : réserver une chambre prise
  # (confirmée) sur ces dates la rend indisponible, qu'elle ait été prise par un
  # gîte entier ou par une autre réservation chambres seules. Les room_ids sont
  # bornés aux chambres de CE gîte (anti-injection cross-gîte). Sans room_ids
  # exploitables, on retombe sur la dispo du gîte entier.
  def rooms_available_between?(room_ids, from_date, to_date)
    ids = Array(room_ids).map(&:to_i).reject(&:zero?).uniq
    return self_available_between?(from_date, to_date) if ids.empty?

    # room_ids fournis mais AUCUN n'appartient à ce gîte : réponse conservatrice
    # (revue Forge F1) — « indisponible » plutôt que d'avaliser une occupation
    # fantôme (Booking sans aucune Reservation, invisible du calendrier).
    scoped = rooms.where(id: ids).pluck(:id)
    return false if scoped.empty?

    # Même contrat de dates que `self_available_between?` (issue #94) : `(from_date,
    # to_date)` est une fenêtre de séjour `[from_date, to_date)`. Les `Reservation`
    # sont NUITÉES → on borne la requête aux nuits `from_date..(to_date-1)` (borne
    # haute excluant le jour de départ), avec le même garde-fou `max` pour l'appel
    # nuit-unique `(d, d)`. Les `Unavailability` restent en journées pleines (inclusif).
    last_night = [to_date - 1, from_date].max
    Reservation.includes(:booking)
               .where(date: from_date..last_night, room: scoped, booking: { status: Stay::BLOCKING_STATUSES })
               .none? && unavailabilities.where(date: from_date..to_date).none?
  end

  # The set of lodgings whose occupancy entangles with this one (self + its
  # components if composite, self + its composites if component).
  def entangled_lodgings_including_self
    ([self] + composed_of_lodgings.to_a + part_of_lodgings.to_a).uniq
  end

  def average_booking_duration(start_date, end_date)
    selected_bookings = bookings_for_date_range(start_date, end_date)
    durations = selected_bookings.map do |booking|
      (booking.to_date - booking.from_date).to_i
    end
    (durations.sum / durations.size)
  rescue
    0.0
  end

  def average_booking_people(start_date, end_date)
    selected_bookings = bookings_for_date_range(start_date, end_date)
    people_count = selected_bookings.map do |booking|
      booking.adults + booking.children
    end
    (people_count.sum / people_count.size)
  rescue
    0.0
  end

  def average_booking_revenue(start_date, end_date)
    selected_bookings = bookings_for_date_range(start_date, end_date)
    revenues = selected_bookings.earning.sum(:price_cents)
    if revenues.zero?
      0.0
    else
      (revenues / selected_bookings.count).to_i
    end
  end

  def average_night_revenue(start_date, end_date)
    selected_bookings = bookings_for_date_range(start_date, end_date)
    revenues = selected_bookings.earning.sum(:price_cents)
    if revenues.zero?
      0.0
    else
      nights = selected_bookings.collect { |b| (b.to_date - b.from_date).to_i }.sum
      (revenues / nights).to_i
    end
  end

  # « Ce gîte est-il occupé ce jour-là ? » — question de DISPONIBILITÉ, donc
  # `Stay::BLOCKING_STATUSES` (confirmé ET pré-confirmé), comme
  # `self_available_between?`.
  def booked_on?(date)
    Reservation.includes(:booking)
               .where(
                 date: date,
                 room: rooms.pluck(:id),
                 booking: { status: Stay::BLOCKING_STATUSES }
               ).exists?
  end

  # ⚠️ STATISTIQUES, PAS DISPONIBILITÉ. Cette portée alimente les écrans
  # Rapports (`count_bookings`, `count_people`, `average_booking_*`,
  # `occupied_beds_count`) : elle reste bornée à `confirmed`. Un séjour
  # pré-confirmé occupe le calendrier mais n'a rien encaissé — il n'a donc rien
  # à faire dans une moyenne de revenu ni dans un décompte d'activité réalisée
  # (décision Michael 2026-09-08).
  def bookings_for_date_range(start_date, end_date)
    bookings.where(status: "confirmed", from_date: start_date..end_date)
  end

  def count_bookings(start_date, end_date)
    bookings_for_date_range(start_date, end_date).count
  end

  def count_people(start_date, end_date)
    bookings_for_date_range(start_date, end_date).collect { |b|
      b.adults + b.children
    }.sum
  end

  def form_label
    "#{name} (#{summary})"
  end

  def is_cheveche?
    self.name == "La Chevêche"
  end

  def is_hulotte?
    self.name == "La Hulotte"
  end

  def is_grand_duc?
    self.name == "Le Grand-Duc"
  end

  def is_tiny?
    self.name == "Tiny house"
  end

  # def occupancy_nights(start_date, end_date)
  #   dates = Reservation.includes(:booking)
  #     .where(date: start_date..end_date, booking: { status: "confirmed", lodging: self })
  #     .pluck(:date).uniq
  # end

  # ⚠️ STATISTIQUE (écrans Rapports), pas disponibilité : reste bornée à
  # `confirmed` — cf. `bookings_for_date_range`.
  def occupancy_rate(start_date, end_date, opts={})
    days_count = (end_date - start_date + 1).to_i
    dates = Reservation.includes(:booking)
      .where(date: start_date..end_date, booking: { status: "confirmed", lodging: self })
      .pluck(:date).uniq
    if opts[:weekends_only]
      days_count = count_weekend_days(start_date, end_date)
      # filter dates on weekends only (Fridays and Saturdays)
      dates = dates.select do |date|
        date.wday == 5 || date.wday == 6
      end
    end
    (dates.count.to_f / days_count.to_f * 100).to_i
  end

  # ⚠️ ARGENT ENCAISSABLE, pas disponibilité : `confirmed` uniquement. Compter
  # ici un séjour pré-confirmé gonflerait le chiffre d'affaires avec des
  # demandes que l'équipe peut encore refuser.
  def revenues(start_date, end_date)
    bookings_for_date_range(start_date, end_date).earning.sum(:price_cents)
  end

  # Number of occupied beds for a specific period
  def occupied_beds_count(start_date, end_date)
    counter = 0
    bookings_for_date_range(start_date, end_date).each do |booking|
      (booking.from_date..booking.to_date - 1).each do |date|
        if (start_date..end_date).cover?(date)
          counter += booking.adults + booking.children
        end
      end
    end
    counter
  end

  def beds_average_value(start_date, end_date)
    value = 0
    nights = 0
    earning_ids = bookings_for_date_range(start_date, end_date).earning.ids.to_set
    bookings_for_date_range(start_date, end_date).each do |booking|
      (booking.from_date..booking.to_date - 1).each do |date|
        if (start_date..end_date).cover?(date)
          nights += 1
          value += booking.price_cents / booking.nights_count / booking.beds_count if earning_ids.include?(booking.id)
        end
      end
    end
    if value > 0 && nights > 0
      value.to_f / nights.to_f
    else
      0.0
    end
  end

  private

  def airbnb_ical_url_from_airbnb
    return if airbnb_ical_url.nil? || Airbnb::Feed.valid_url?(airbnb_ical_url)

    errors.add(:airbnb_ical_url, "Colle le lien d’exportation d’Airbnb : il commence par https://www.airbnb et finit par .ics, avec parfois un code derrière.")
  end

  def count_weekend_days(start_date, end_date)
    days = 0
    (start_date..end_date).each do |date|
      days += 1 if date.wday == 5 || date.wday == 6
    end
    days
  end
end
