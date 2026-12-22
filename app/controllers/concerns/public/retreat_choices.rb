module Public
  # Ce que partagent la demande et le devis d'une mise au vert : les choix
  # envoyés par la page, le frein aux envois en rafale, le retour des erreurs.
  module RetreatChoices
    extend ActiveSupport::Concern

    # Des appels publics qui coûtent : VIES, l'écriture en base, un email. Même
    # magasin en mémoire et même clé hachée que `SiteHitsController`.
    RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new(size: 1.megabyte)
    RATE_LIMIT_KEY = lambda {
      Digest::SHA256.hexdigest("#{Rails.application.secret_key_base}|#{SiteStats::Tracker.client_ip(request)}")
    }

    CHOICES = [
      :formula, :mode, :arrival, :margin, :moment, :people, :sleepers, :lodging_id, :facilitator, :tiny, :hall,
      :donkeys, :donkeys_day, :donkeys_people, :tour, :disc, :disc_people, :referral, :quote,
      :organization, :organization_type, :first_name, :last_name, :email, :phone, :project,
      :invoice_requested, :billing_name, :billing_vat, :billing_no_vat, :billing_address, :billing_zip,
      :billing_city, :billing_country, { months: [], meals: [], slots: {} }
    ].freeze

    included { layout "retreat" }

    private

    # Formulaire en français seulement : la langue choisie ailleurs reste intacte.
    def switch_locale(&action) = I18n.with_locale(:fr, &action)

    # La page envoie ses champs en camelCase, comme elle les reçoit.
    def choices
      @choices ||= begin
        raw = params.fetch(:choices, {})
        raw = raw.respond_to?(:deep_transform_keys) ? raw.deep_transform_keys(&:underscore) : ActionController::Parameters.new
        raw.permit(*CHOICES)
      end
    end

    def selection = @selection ||= Retreats::Selection.new(choices, availability: availability)
    def availability = @availability ||= Retreats::Availability.new

    def redirect_with_errors(**errors)
      redirect_to public_retreat_path(etape: "coordonnees"), inertia: { errors: errors }
    end

    # La mesure ne doit jamais gêner une demande (cf. `ReservationsController`).
    def track_funnel(name)
      SiteStats::Tracker.new(request).record(kind: "event", name: name, path: request.path)
    rescue StandardError => error
      Rails.logger.warn("[site_stats] #{name} non enregistré : #{error.class}")
    end
  end
end
