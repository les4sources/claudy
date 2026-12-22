module Accounting
  # Donner un tiers à une ligne 40 / 44 qui n'en a pas (Michael, 2026-12-22 :
  # 467 187 € de paiements au 440000 sans tiers). La ligne d'écriture change,
  # avec sa version PaperTrail ; l'affectation de banque qui l'a produite suit,
  # pour qu'une nouvelle passation garde le tiers. Refusé sur un exercice clos.
  class AssignThirdParty
    class Refused < StandardError; end

    def initialize(line:, third_party:, user: nil)
      @line = line
      @third_party = third_party
      @user = user
    end

    def run!
      raise Refused, "Choisis un tiers." unless @third_party
      raise Refused, "Cette ligne a déjà un tiers." if @line.third_party_id
      raise Refused, "Seules les lignes clients (40) et fournisseurs (44) prennent un tiers ici." \
        unless @line.general_account.code.start_with?("40", "44")
      raise Refused, "Cette écriture est verrouillée (exercice clôturé)." if @line.journal_entry.locked?

      PaperTrail.request(whodunnit: whodunnit) do
        JournalLine.transaction do
          @line.update!(third_party: @third_party)
          sync_allocation
        end
      end
      @line
    end

    private

    def whodunnit = [@user&.email, "tiers donné au lettrage"].compact.join(" : ")

    # L'affectation de la ligne de banque qui a produit la ligne : même compte,
    # même montant, sans tiers. Elle est figée une fois passée (validation) ;
    # on n'y change que le tiers, sans toucher à ce qui a été passé.
    def sync_allocation
      entry = @line.journal_entry
      return unless entry.source_type == "CashEntry"

      allocation = CashAllocation.where(cash_entry_id: entry.source_id, general_account_id: @line.general_account_id, third_party_id: nil)
                                 .find { |a| a.amount_cents.abs == @line.amount_cents }
      allocation&.update_columns(third_party_id: @third_party.id, updated_at: Time.current)
    end
  end
end
