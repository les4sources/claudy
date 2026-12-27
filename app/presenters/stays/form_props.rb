module Stays
  # Le formulaire d'un séjour (`stays/new`, `stays/edit`). Après un refus, la
  # saisie ne repart pas d'ici : elle est restée à l'écran, avec les erreurs.
  class FormProps
    SPACES = { "grande_salle" => "Grande salle", "petite_salle" => "Petite salle", "cuisine_pro" => "Cuisine pro" }.freeze
    PER_NIGHT = %w[tente van hamac_simple hamac_double].freeze
    PLATFORMS = { "web" => "Réservation directe", "airbnb" => "Airbnb", "bookingdotcom" => "Booking.com" }.freeze

    def initialize(stay:, draft:, user:, view:)
      @stay = stay
      @draft = draft
      @user = user
      @view = view
      @lodgings = FormLive.lodgings
      SpaceGridPrefill.apply!(draft, FormLive.days(draft))
    end

    # `customer_id` : le client déjà choisi. `copy` : le service de duplication
    # et le séjour copié, quand on part d'un autre séjour.
    def new(customer_id: nil, copy_of: nil, duplicate: nil)
      form(customer: Customer.find_by(id: customer_id), submit: view.stays_path, back: view.stays_path)
        .merge(copy: (copy(copy_of, duplicate) if copy_of))
    end

    def edit(return_to: nil)
      decorated = stay.decorate
      form(customer: stay.customer, submit: view.stay_path(stay), back: return_to || view.stay_path(stay), return_to: return_to).merge(
        stay: { id: stay.id, name: decorated.display_name.presence || "Sans client", url: view.stay_path(stay),
                status: decorated.status_pill, canceled: stay.status.in?(Stay::CANCELED_STATUSES), origin: origin(decorated),
                duplicate_url: view.new_stay_path(duplicate_from: stay.id) }
      )
    end

    private

    attr_reader :stay, :draft, :user, :view, :lodgings

    def form(customer:, submit:, back:, return_to: nil)
      {
        initial: initial(customer),
        live: FormLive.new(draft: draft, user: user, stay: stay, lodgings: lodgings).to_h,
        options: options,
        rates: rates,
        editor: { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") },
        return_to: return_to,
        urls: { submit: submit, quote: view.quote_stays_path, customers: view.search_customers_path, index: view.stays_path, back: back }
      }
    end

    # Les tableaux `spaces` et `nights` suivent l'ordre de SPACES et PER_NIGHT :
    # en clés d'objet, « grande_salle » arriverait en camelCase dans la page.
    def initial(customer)
      {
        customer: customer && { id: customer.id, name: customer.display_name, email: customer.email, phone: customer.phone },
        arrival_date: draft.arrival_date&.iso8601.to_s, departure_date: draft.departure_date&.iso8601.to_s,
        arrival_time: draft.arrival_time.to_s, departure_time: draft.departure_time.to_s,
        adults: count(draft.adults), children: count(draft.children), dogs_count: count(draft.dogs_count),
        group_name: draft.group_name.to_s, category: draft.category.to_s,
        rooms_mode: draft.rooms_mode?, lodging_id: draft.lodging_id.to_s, room_ids: draft.room_ids,
        lodging_nights: Array(draft.lodging_night_ids).map(&:to_s), extra_lodging: draft.extra_lodging_id.present?,
        spaces: SPACES.keys.map { |key| Array(draft.space_slots && draft.space_slots[key]).map(&:to_s) },
        halls: rows(draft.halls, :kind, :date, :period), spaces_note: draft.spaces_note.to_s,
        nights: PER_NIGHT.map { |key| Array((draft.per_night_resources || {})[key]).map { |value| count(value) } },
        linen_single: count(draft.linen_single), linen_double: count(draft.linen_double), linen_included: draft.linen_included,
        activities: rows(draft.experiences, :availability_id, :participants),
        meals: rows(draft.meals, :id, :kind, :moment, :date, :people, :notes), terraces: rows(draft.terrasses, :date, :people),
        source: source, platform: platform, status: stay.status.presence || "pending",
        internal_notes: stay.internal_notes&.body&.to_html.to_s, public_notes: stay.public_notes&.body&.to_html.to_s,
        price_override_cents: stay.price_override_cents, invoice_status: stay.invoice_status.to_s
      }
    end

    def options
      kinds = MealOrder::KIND_LABELS.slice(*(Kitchen::Config.enabled_kinds | Array(draft.meals).map { |meal| meal[:kind].to_s }))
      extra = lodgings.find { |lodging| !Pricing::Catalog.site_lodging?(lodging.name) }
      {
        lodgings: lodgings.map do |lodging|
          { value: lodging.id.to_s, label: lodging.name, hint: lodging.summary.presence,
            rooms: lodging.rooms.sort_by { |room| room.level.to_i }.map { |room| { value: room.id, label: room.name_with_level.presence || room.name } } }
        end,
        extra: extra && { id: extra.id, name: extra.name, night_cents: Pricing::Catalog.lodging_from_night_cents(extra.name).to_i },
        spaces: SPACES.map { |value, label| { value: value, label: label, hint: view.space_rate_hint(value) } },
        meal_kinds: choices(kinds), meal_moments: choices(MealOrder::MOMENT_LABELS), categories: choices(Stay::CATEGORIES),
        # Une valeur historique hors liste reste proposée : sinon enregistrer la
        # remplacerait en silence.
        sources: (Stay::ADMIN_SELECTABLE_SOURCES | [source]).map { |value| { value: value, label: view.stay_source_label(value) } },
        platforms: choices({ **PLATFORMS, platform => PLATFORMS.fetch(platform, platform) }),
        statuses: (Stay::STATUSES_ADMIN_CREATABLE | [stay.status.presence || "pending"]).map { |value| { value: value, label: view.stay_status_label(value) } },
        invoices: [{ value: "", label: "Non requise" }, *choices(Stay::INVOICE_STATUSES)]
      }
    end

    def rates
      { tente: Pricing::Catalog.camping_per_person_night_cents("tente"), van: Pricing::Catalog.van_per_night_cents,
        hamac_simple: Pricing::Catalog.hamac_rate("simple"), hamac_double: Pricing::Catalog.hamac_rate("double"),
        linen_single: Pricing::Catalog.linen_rate("single_bed"), linen_double: Pricing::Catalog.linen_rate("double_bed"),
        terrace: Pricing::Catalog.terrace_per_person_day_cents }
    end

    def copy(source, duplicate)
      period = [source.arrival_date, source.departure_date].compact.map { |date| long_date(date) }.uniq.join(" au ")
      { id: source.id, name: source.customer&.display_name, period: period.presence, dated: draft.arrival_date.present?,
        url: view.new_stay_path(duplicate_from: source.id),
        missing: Array(duplicate&.unmatched_experiences).map { |lost| "#{lost[:name]} (#{I18n.l(lost[:date], format: '%-d %B')})" } }
    end

    # Le contact porté par la réservation d'origine, quand le client ne le dit
    # pas (un import rattaché à un client fourre-tout).
    def origin(decorated)
      return unless decorated.origin_contacts_worth_showing?

      { catch_all: decorated.catch_all_customer?,
        contacts: decorated.origin_contacts.map do |contact|
          group = ("groupe « #{contact[:group]} »" if contact[:group].present?)
          "#{[contact[:name], group, contact[:email], contact[:phone]].compact_blank.join(', ')} (#{contact[:label]} #{contact[:reference]})"
        end }
    end

    # Un séjour neuf est une saisie de l'équipe : le canal « réservation en
    # ligne », défaut de la base, ne doit pas arriver ici.
    def source = (stay.source.presence if stay.persisted?) || "manual"

    def platform
      @platform ||= (stay.persisted? && LodgingBookings.for(stay).main&.platform.presence) || "web"
    end

    def choices(labels) = labels.map { |value, label| { value: value, label: label } }
    def count(value) = value.to_i.positive? ? value.to_i.to_s : ""
    def long_date(date) = I18n.l(date, format: "%-d %B %Y")

    def rows(list, *fields)
      Array(list).map { |row| row.symbolize_keys.then { |hash| fields.index_with { |field| hash[field].to_s } } }
    end
  end
end
