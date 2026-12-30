module Accounting
  # Lettrer (Michael, 2026-12-22) : pointer ensemble des lignes d'un compte de
  # tiers dont le total fait zéro — une facture et ce qui la paie. Même
  # structure, même compte, même tiers, aucune déjà lettrée.
  #
  # Les virements internes (58) suivent leur propre règle : pas de tiers, et le
  # total peut ne pas faire zéro (un emprunt à la caisse rendu à moitié).
  #
  # Le lettrage ne change ni écriture ni solde : la colonne se pose en
  # `update_all`, y compris sur une écriture verrouillée par une clôture (on
  # lettre encore l'à-nouveau d'un exercice clos).
  class LetterLines
    class Refused < StandardError; end

    def initialize(lines:, user: nil)
      @lines = lines.to_a
      @user = user
    end

    def run!
      check!
      ::Lettering.transaction do
        first = @lines.first
        lettering = ::Lettering.create!(
          legal_entity: first.journal_entry.legal_entity, general_account: first.general_account,
          third_party: first.third_party, user: @user,
          code: ::Lettering.next_code(legal_entity: first.journal_entry.legal_entity, general_account: first.general_account)
        )
        JournalLine.where(id: @lines.map(&:id), lettering_id: nil).update_all(lettering_id: lettering.id, updated_at: Time.current)
        lettering
      end
    end

    private

    def check!
      raise Refused, "Choisis au moins deux lignes à lettrer." if @lines.size < 2
      raise Refused, "Une de ces lignes est déjà lettrée : délettre-la d'abord." if @lines.any?(&:lettering_id)
      raise Refused, "Les lignes doivent être de la même structure." if @lines.map { |l| l.journal_entry.legal_entity_id }.uniq.size > 1
      raise Refused, "Les lignes doivent être sur le même compte." if @lines.map(&:general_account_id).uniq.size > 1
      return check_transfers! if transfers?

      raise Refused, "Les lignes doivent être d'un même tiers : attribue d'abord un tiers aux lignes qui n'en ont pas." \
        if @lines.any? { |l| l.third_party_id.nil? } || @lines.map(&:third_party_id).uniq.size > 1
      unless @lines.first.general_account.code.start_with?("40", "44")
        raise Refused, "Seuls les comptes clients (40) et fournisseurs (44) se lettrent."
      end

      total = @lines.sum(&:signed_cents)
      return if total.zero?

      raise Refused, "Les lignes ne font pas zéro : il reste #{euros(total.abs)} au #{total.positive? ? 'débit' : 'crédit'}."
    end

    def transfers? = @lines.first.general_account.code.start_with?(InternalTransfers::PREFIX)

    def check_transfers!
      return if @lines.map(&:side).uniq.size > 1

      raise Refused, "Choisis au moins un départ et une arrivée : ces lignes vont toutes dans le même sens."
    end

    def euros(cents) = ActiveSupport::NumberHelper.number_to_currency(cents / 100.0, unit: "€", format: "%n %u", separator: ",", delimiter: " ")
  end
end
