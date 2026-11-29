module GiftVouchers
  # Annule une utilisation de bon cadeau (encodée par erreur, séjour annulé…).
  # Tout ou rien : le paiement est retiré, l'écriture contre-passée, et le
  # montant revient sur le bon. On n'efface rien : PaperTrail et la
  # contre-passation gardent la trace.
  class CancelRedemption < ServiceBase
    def initialize(redemption:, user: nil, on: Date.current)
      @redemption = redemption
      @user = user
      @on = on
    end

    def run
      catch_error(context: { redemption: @redemption.id }) { cancel }
    end

    def run!
      cancel
    end

    private

    def cancel
      ApplicationRecord.transaction do
        Payment.find_by(id: @redemption.payment_id)&.soft_delete!(validate: false)
        if @redemption.journal_entry.present?
          Accounting::ReverseEntry.new(journal_entry: @redemption.journal_entry, entry_date: @on,
                                       label: "Annulation — #{@redemption.journal_entry.label}",
                                       whodunnit: @user&.email).run!
        end
        @redemption.soft_delete!(validate: false)
        @redemption.stay&.set_payment_status
      end
      true
    end
  end
end
