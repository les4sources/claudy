module Retreats
  # Enregistre un devis au lieu d'une demande : mêmes vérifications que
  # `SubmitRequest`, mais ni séjour, ni date bloquée.
  class SaveQuote
    attr_reader :quote, :errors

    def initialize(selection, choices:)
      @selection = selection
      @choices = choices
      @errors = {}
    end

    def run
      draft = @selection.draft
      billing = Reservations::BillingCheck.new(draft)
      billing.valid?
      @errors = @selection.errors.merge(billing.errors)
      return false if @errors.any?

      @quote = RetreatQuote.create!(
        organization: @selection.text("organization"), email: @selection.text("email"),
        choices: @choices, document: QuoteDocument.new(@selection, billing: draft).to_h
      )
    end
  end
end
