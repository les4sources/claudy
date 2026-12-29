module Events
  # Détache une part de la facture qui la comprenait : elle redevient due, et
  # l'écriture qui l'avait reprise est contre-passée.
  class UnlinkInvoice < ServiceBase
    def initialize(line:, whodunnit: nil)
      @line = line
      @whodunnit = whodunnit
    end

    def run = catch_error(context: { event_settlement_line: @line&.id }) { unlink }
    def run! = unlink

    private

    def unlink
      PaperTrail.request(whodunnit: @whodunnit || "event_settlement") do
        ApplicationRecord.transaction do
          @line.lock!
          raise LinkInvoice::Refused, "Cette part n'est liée à aucune facture." unless @line.invoiced?

          reverse(JournalEntry.find_by!(source: @line, journal: "purchases"))
          @line.update!(purchase_invoice: nil)
          @line.event_settlement.refresh_status!
        end
      end
      @line
    end

    def reverse(entry)
      closed = LinkInvoice.closed_books(entry)
      raise LinkInvoice::Refused, closed if closed

      Accounting::ReverseEntry.new(journal_entry: entry, entry_date: Date.current, whodunnit: @whodunnit).run!
      # La part doit pouvoir être liée de nouveau : une source, une écriture.
      JournalEntry.where(id: entry.id).update_all(source_type: nil, source_id: nil)
    end
  end
end
