module Finance
  # Lire une écriture et changer le compte d'une ligne sans quitter l'écran :
  # ce que partagent le grand livre et la revue de l'année. Les deux se chargent
  # au clic seulement (`InertiaRails.optional`).
  module LedgerReading
    extend ActiveSupport::Concern

    private

    # `entry` : l'écriture lue en fenêtre (`?ecriture=`). `refusal` : ce qui
    # empêche de changer le compte d'une ligne (`?ligne=`).
    def on_demand_props
      { entry: InertiaRails.optional { entry_props }, refusal: InertiaRails.optional { refusal_props } }
    end

    def entry_props
      entry = JournalEntry.includes(*Bookkeeping::JournalEntryProps::INCLUDES).find_by(id: params[:ecriture])
      return if entry.nil?

      Bookkeeping::JournalEntryProps.new(view: helpers).sheet(entry).merge(url: entry_url(entry))
    end

    def refusal_props
      line = JournalLine.find_by(id: params[:ligne])
      return if line.nil? || entity_reader?

      reason = Accounting::ChangeLineAccount.new(line: line).refusal
      { reason: reason, origin: (Accounting::EntryOrigin.new(line.journal_entry).path if reason) }
    end

    # La fiche de l'écriture ; pour une opération diverse, la sienne (motif,
    # pièce, extourne).
    def entry_url(entry)
      entry.source_type == "ManualEntry" && !entity_reader? ? finance_manual_entry_path(entry.source_id) : finance_journal_entry_path(entry)
    end
  end
end
