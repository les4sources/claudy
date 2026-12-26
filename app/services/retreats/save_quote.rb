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
      billing = Reservations::BillingCheck.new(draft, tu: tu?)
      billing.valid?
      @errors = @selection.errors.merge(billing.errors)
      return false if @errors.any?

      @quote = RetreatQuote.create!(attributes(draft))
    end

    private

    def tu? = false

    def attributes(draft)
      { kind: "retreat", organization: @selection.text("organization"), email: @selection.text("email"),
        choices: @choices, document: document(draft).to_h }
    end

    def document(draft) = QuoteDocument.new(@selection, billing: draft)
  end
end
