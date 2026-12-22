module Public
  # Formulaire public des mises au vert, /reservation/mise-au-vert (Michael,
  # 2026-12-22), à la place du formulaire Tally. Écran React (Inertia) dans la
  # charte du funnel, avec son propre point d'entrée (`entrypoints/retreat.tsx`).
  # Il VOUVOIE, contrairement au reste de Claudy (Michael, 2026-12-22).
  #
  # Les trois étapes vivent dans la page ; le serveur donne les jours libres,
  # calcule le prix (`quote`), vérifie le numéro de TVA (`vat`) et enregistre.
  class RetreatsController < Public::BaseController
    layout "retreat"

    SESSION_KEY = :retreat_request
    # Deux appels publics qui coûtent : VIES et l'écriture d'un séjour. Même
    # magasin en mémoire et même clé hachée que `SiteHitsController`.
    RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new(size: 1.megabyte)
    RATE_LIMIT_KEY = lambda {
      Digest::SHA256.hexdigest("#{Rails.application.secret_key_base}|#{SiteStats::Tracker.client_ip(request)}")
    }

    rate_limit to: 20, within: 1.minute, only: :vat, name: "vat", store: RATE_LIMIT_STORE, by: RATE_LIMIT_KEY,
               with: -> { render json: { status: "unavailable" } }
    rate_limit to: 10, within: 10.minutes, only: :create, name: "create", store: RATE_LIMIT_STORE, by: RATE_LIMIT_KEY,
               with: -> { redirect_with_errors(base: "Trop d'envois d'affilée. Réessayez dans quelques minutes, ou appelez Malau.") }

    def show
      track_funnel("funnel_dates") unless request.inertia?
      render inertia: "public/retreats/show",
             props: { catalog: Retreats::FormProps.new(availability).to_h, referral: Stay.referral_key(params[:ref]) }
    end

    # Le prix, recalculé à chaque choix. Rien n'est enregistré.
    def quote
      track_funnel("funnel_contact") if params[:step] == "coordonnees"
      render json: camelize(Retreats::Estimate.new(selection).to_h)
    end

    # Vérifié en quittant le champ. VIES injoignable ne bloque jamais.
    def vat
      number = Reservations::VatNumber.normalize(params[:number], country: params[:country])
      status = if !Reservations::VatNumber.valid?(number) then "format"
      elsif !Reservations::VatNumber.vies_checkable?(number) then "not_applicable"
      else Vies::Client.check(number).status
      end
      render json: { status: status, number: number }
    end

    def create
      submission = Retreats::SubmitRequest.new(selection)
      return redirect_with_errors(**submission.errors) unless submission.run

      estimate = Retreats::Estimate.new(selection).to_h
      deliver_emails(submission.stay, estimate)
      track_funnel("funnel_request")
      session[SESSION_KEY] = {
        "token" => submission.stay.token, "choices" => selection.summary, "estimate" => estimate,
        "first_name" => selection.text("first_name"), "email" => selection.text("email"),
        "billing_name" => (selection.text("billing_name") if selection.invoice?)
      }
      redirect_to public_retreat_thanks_path
    end

    # La demande qu'on vient d'envoyer, depuis la session de ce navigateur.
    def thanks
      request_sent = session[SESSION_KEY]
      return redirect_to(public_retreat_path) if request_sent.blank?

      render inertia: "public/retreats/thanks", props: {
        catalog: Retreats::FormProps.new(availability).to_h,
        choices: request_sent["choices"], estimate: request_sent["estimate"],
        first_name: request_sent["first_name"], email: request_sent["email"], billing_name: request_sent["billing_name"]
      }
    end

    private

    # Formulaire en français seulement : la langue choisie ailleurs reste intacte.
    def switch_locale(&action) = I18n.with_locale(:fr, &action)

    CHOICES = [
      :formula, :mode, :arrival, :margin, :moment, :people, :sleepers, :lodging_id, :facilitator, :tiny, :hall,
      :donkeys, :donkeys_day, :donkeys_people, :tour, :disc, :disc_people, :referral,
      :organization, :organization_type, :first_name, :last_name, :email, :phone, :project,
      :invoice_requested, :billing_name, :billing_vat, :billing_no_vat, :billing_address, :billing_zip,
      :billing_city, :billing_country, { months: [], meals: [], slots: {} }
    ].freeze
    private_constant :CHOICES

    # La page envoie ses champs en camelCase, comme elle les reçoit.
    def selection
      @selection ||= begin
        raw = params.fetch(:choices, {})
        raw = raw.respond_to?(:deep_transform_keys) ? raw.deep_transform_keys(&:underscore) : ActionController::Parameters.new
        Retreats::Selection.new(raw.permit(*CHOICES), availability: availability)
      end
    end

    def availability = @availability ||= Retreats::Availability.new

    def redirect_with_errors(**errors)
      redirect_to public_retreat_path(etape: "coordonnees"), inertia: { errors: errors }
    end

    def deliver_emails(stay, estimate)
      ReservationMailer.retreat_request(stay, estimate, flexible: selection.flexible?).deliver_later
      ReservationMailer.team_new_request(stay).deliver_later
    end

    def camelize(hash) = hash.deep_transform_keys { |key| key.to_s.camelize(:lower) }

    # La mesure ne doit jamais gêner une demande (cf. `ReservationsController`).
    def track_funnel(name)
      SiteStats::Tracker.new(request).record(kind: "event", name: name, path: request.path)
    rescue StandardError => error
      Rails.logger.warn("[site_stats] #{name} non enregistré : #{error.class}")
    end
  end
end
