module Public
  # Le devis d'une mise au vert (Michael, 2026-12-22) : à la dernière étape, le
  # client peut garder son prix en PDF au lieu d'envoyer sa demande. Il le
  # retrouve par son lien, d'où il rouvre le formulaire rempli.
  class RetreatQuotesController < Public::BaseController
    include RetreatChoices

    rate_limit to: 10, within: 10.minutes, only: :create, name: "quote", store: RATE_LIMIT_STORE, by: RATE_LIMIT_KEY,
               with: -> { redirect_with_errors(base: "Trop de devis d'affilée. Réessayez dans quelques minutes, ou appelez Malau.") }

    rescue_from ActiveRecord::RecordNotFound, with: :render_404

    def create
      saving = Retreats::SaveQuote.new(selection, choices: choices.to_h.except("quote"))
      return redirect_with_errors(**saving.errors) unless saving.run

      ReservationMailer.retreat_quote(saving.quote).deliver_later
      redirect_to public_retreat_quote_document_path(saving.quote)
    end

    def show
      quote = RetreatQuote.find_by!(token: params[:token])
      respond_to do |format|
        format.pdf { send_data Retreats::QuotePdf.new(quote).render, filename: quote.filename, type: :pdf, disposition: "inline" }
        format.html { render inertia: "public/retreats/quote", props: page_props(quote) }
      end
    end

    private

    def page_props(quote)
      document = quote.document.deep_symbolize_keys
      {
        number: quote.number, valid_until: I18n.l(quote.valid_until, format: "%-d %B %Y"), expired: quote.expired?,
        requested: quote.stay_id.present?, email: quote.email,
        title: document[:title], dates: document[:dates], group: document[:group],
        estimate: document.slice(:total_cents, :per_person_cents, :deposit_cents, :caution_cents)
                          .merge(lines: document[:lines].map { |line| line.slice(:label, :amount_cents) }),
        pdf_path: public_retreat_quote_document_path(quote, format: :pdf),
        request_path: public_retreat_path(etape: "coordonnees", devis: quote.token)
      }
    end
  end
end
