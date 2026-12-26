module Customers
  # Les clients vus par le Pôle Accueil : la liste, la fiche, le formulaire et la
  # fusion de deux clients (`customers/index`, `show`, `edit`, `merge`,
  # `merge_preview`).
  class PageProps
    TYPE_LABELS = { "individual" => "Particulier", "organization" => "Organisation" }.freeze
    LANGUAGE_LABELS = { "fr" => "Français", "nl" => "Nederlands", "en" => "English" }.freeze

    def initialize(view:)
      @view = view
    end

    def index(customers, filters:, total:, per_page:)
      {
        customers: customers.map do |customer|
          identity(customer).merge(url: view.customer_path(customer), stays_count: customer.stays_count.to_i,
                                   upcoming_count: customer.upcoming_stays_count.to_i)
        end,
        filters: filters,
        page: customers.current_page.to_i,
        pages: customers.total_pages,
        total: total,
        per_page: per_page,
        url: view.customers_path
      }
    end

    # `upcoming` et `past` : des séjours préchargés (`preload_stays_composition`).
    def show(customer, upcoming:, past:)
      {
        customer: identity(customer).merge(
          phone: customer.phone.presence,
          organization_name: (customer.organization_name.presence if customer.organization?),
          vat_number: (customer.vat_number.presence if customer.organization?),
          language: LANGUAGE_LABELS.fetch(customer.language, customer.language),
          internal: customer.internal?,
          notes_html: (customer.notes.to_s if customer.notes.body.present?)
        ),
        upcoming: upcoming.map { |stay| stay_row(stay) },
        past: past.map { |stay| stay_row(stay) },
        emails: customer.sent_emails.recent.select(:id, :customer_id, :subject, :sent_at, :delivery_issue).map { |email| email_row(email) },
        deletion_blocker: customer.deletion_blocker,
        urls: {
          index: view.customers_path, show: view.customer_path(customer), edit: view.edit_customer_path(customer),
          merge: view.merge_customer_path(customer), reassign: view.reassign_customer_path(customer),
          stay_merge: { setup: view.merge_setup_stays_path, preview: view.merge_preview_stays_path, commit: view.merge_stays_path }
        }
      }
    end

    # Un email envoyé, ouvert depuis la fiche (`?email=12`). Le HTML porte ses
    # propres styles : l'écran l'isole dans une iframe sans script.
    def email(email)
      email = email.decorate
      email_row(email).merge(
        to: email.to_email,
        sent_at: moment(email.sent_at, "%A %-d %B %Y à"),
        issue_at: (moment(email.delivery_issue_at, "%-d %B à") if email.delivery_issue_at),
        issue_detail: email.delivery_issue_detail.presence,
        tag: email.tag.presence,
        html: (email.body_html if email.html_body?),
        text: email.body_text.presence
      )
    end

    # À qui réassigner des séjours : tout le monde sauf lui.
    def targets(customer)
      Customer.where.not(id: customer.id).order(:first_name, :last_name, :email)
              .map { |other| { value: other.id.to_s, label: [other.name, (other.email if other.explicit_name)].compact_blank.join(" · ") } }
    end

    def form(customer)
      {
        customer: customer.slice(:first_name, :last_name, :email, :phone, :customer_type, :organization_name, :vat_number, :language)
                          .transform_values(&:to_s).merge(name: customer.name, internal: customer.internal?, notes_html: customer.notes.to_s),
        types: options(TYPE_LABELS.slice(*Customer::CUSTOMER_TYPES)),
        languages: options(LANGUAGE_LABELS.slice(*Customer::LANGUAGES)),
        editor: { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") },
        urls: { index: view.customers_path, show: view.customer_path(customer) }
      }
    end

    def merge(customer, candidates, query:)
      {
        customer: identity(customer),
        query: query.to_s,
        candidates: candidates.map { |other| identity(other).merge(url: view.merge_preview_customer_path(customer, target_id: other.id)) },
        urls: { index: view.customers_path, show: view.customer_path(customer) }
      }
    end

    def merge_preview(source, target)
      {
        source: identity(source).merge(stays_count: source.live_stays_count),
        target: identity(target).merge(stays_count: target.live_stays_count),
        urls: { index: view.customers_path, show: view.customer_path(source), back: view.merge_customer_path(source),
                commit: view.merge_commit_customer_path(source, target_id: target.id) }
      }
    end

    private

    attr_reader :view

    def identity(customer)
      { id: customer.id, name: customer.name, email: customer.email.presence, type: TYPE_LABELS[customer.customer_type],
        catch_all: customer.catch_all? }
    end

    def stay_row(stay)
      stay = stay.decorate
      platform = stay.primary_bookable&.try(:platform)
      {
        id: stay.id,
        url: view.stay_path(stay),
        dates: stay.date_range,
        contact: stay.contact_line,
        platform: (platform if StayDecorator::PLATFORM_ICON_PARTIALS.key?(platform)),
        category: stay.category_label.presence,
        composition: view.stay_composition_labels(stay),
        total_cents: stay.total_amount_cents.to_i,
        status: stay.status_pill,
        payment: stay.payment_status_pill
      }
    end

    def email_row(email)
      { id: email.id, subject: email.display_subject, sent_on: moment(email.sent_at, "%-d %B %Y,"), issue: email.decorate.delivery_issue_label }
    end

    # « 3 décembre 2026, 9h30 », et « 14h » quand l'heure est ronde.
    def moment(time, day_format) = view.l(time, format: "#{day_format} %-Hh%M").sub(/h00\z/, "h")

    def options(labels) = labels.map { |value, label| { value: value, label: label } }
  end
end
