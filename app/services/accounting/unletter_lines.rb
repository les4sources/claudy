module Accounting
  # Délettrer : les lignes redeviennent ouvertes, le lettrage disparaît.
  class UnletterLines
    def initialize(lettering:)
      @lettering = lettering
    end

    def run!
      ::Lettering.transaction do
        JournalLine.where(lettering_id: @lettering.id).update_all(lettering_id: nil, updated_at: Time.current)
        @lettering.destroy!
      end
    end
  end
end
