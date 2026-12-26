module Bookkeeping
  # Modifier la ventilation d'une ligne : la ligne, et toutes ses parts.
  class ReallocationProps < BaseProps
    def initialize(entry, view:)
      super(view: view)
      @entry = entry
    end

    def to_h
      allocations = @entry.cash_allocations.includes(:document).ordered.to_a
      {
        entry: { label: @entry.label, amount_cents: @entry.amount_cents, communication: @entry.communication.presence,
                 sub: [long_date(@entry.entry_date), @entry.counterparty_name.presence, @entry.cash_account.name].compact.join(" · "),
                 # Comptabilisée : l'enregistrement contre-passe son écriture.
                 reference: (@entry.journal_entry&.reference if @entry.posted?),
                 entity_id: field(@entry.cash_account.legal_entity_id) },
        parts: allocations.map { |allocation| part(allocation) },
        choices: choices_for(allocations),
        urls: { save: view.finance_cash_entry_reallocation_path(@entry), entry: view.finance_cash_entry_path(@entry) }
      }
    end

    private

    def part(allocation)
      { id: allocation.id, account_id: field(allocation.general_account_id), team_id: field(allocation.team_id),
        entity_id: field(allocation.legal_entity_id), amount_cents: allocation.amount_cents,
        document: CashAllocationDecorator.new(allocation).document_label }
    end

    # Plus les comptes et entités que la ligne porte déjà : un compte désactivé
    # depuis ne doit pas disparaître de sa part en silence à l'enregistrement.
    def choices_for(allocations)
      AllocationChoices.new(view: view).to_h(
        accounts: GeneralAccount.actives.or(GeneralAccount.where(id: allocations.map(&:general_account_id))),
        entities: LegalEntity.actives.or(LegalEntity.where(id: allocations.map(&:legal_entity_id)))
      ).slice(:accounts, :teams, :entities)
    end
  end
end
