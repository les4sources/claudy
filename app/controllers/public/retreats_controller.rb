module Public
  # Formulaire public des mises au vert, /reservation/mise-au-vert (Michael,
  # 2026-12-22), à la place du formulaire Tally. Écran React (Inertia) dans la
  # charte du funnel, avec son propre point d'entrée (`entrypoints/retreat.tsx`).
  # Il VOUVOIE, contrairement au reste de Claudy (Michael, 2026-12-22).
  #
  # Les trois étapes vivent dans la page ; le serveur donne les jours libres,
  # calcule le prix (`quote`), vérifie le numéro de TVA (`vat`) et enregistre.
  class RetreatsController < Public::BaseController
    include RetreatChoices

    SESSION_KEY = :retreat_request

    rate_limit to: 20, within: 1.minute, only: :vat, name: "vat", store: RATE_LIMIT_STORE, by: RATE_LIMIT_KEY,
               with: -> { render json: { status: "unavailable" } }
    rate_limit to: 10, within: 10.minutes, only: :create, name: "create", store: RATE_LIMIT_STORE, by: RATE_LIMIT_KEY,
               with: -> { redirect_with_errors(base: "Trop d'envois d'affilée. Réessayez dans quelques minutes, ou appelez Malau.") }

    def show
      track_funnel("funnel_dates") unless request.inertia?
      render inertia: "public/retreats/show",
             props: { catalog: Retreats::FormProps.new(availability).to_h, referral: Stay.referral_key(params[:ref]),
                      saved: saved_quote }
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

    # `?devis=` : le formulaire rouvert depuis un devis, tel qu'il était rempli.
    def saved_quote
      quote = RetreatQuote.find_by(token: params[:devis]) if params[:devis].present?
      { token: quote.token, choices: quote.choices } if quote
    end

    def deliver_emails(stay, estimate)
      ReservationMailer.retreat_request(stay, estimate, flexible: selection.flexible?).deliver_later
      ReservationMailer.team_new_request(stay).deliver_later
    end

    def camelize(hash) = hash.deep_transform_keys { |key| key.to_s.camelize(:lower) }
  end
end
