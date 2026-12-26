module Public
  # Le devis PDF d'un stage ou d'une formation (Michael, 2026-12-26).
  class WorkshopQuotesController < RetreatQuotesController
    include WorkshopChoices

    private

    def document_path(...) = public_workshop_quote_document_path(...)
    def deliver_email(quote) = ReservationMailer.workshop_quote(quote).deliver_later
  end
end
