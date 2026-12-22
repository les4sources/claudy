module Accounting
  # Extourne une opération diverse (Michael, 2026-12-22) : la même opération,
  # débits et crédits inversés, au PREMIER JOUR de l'exercice suivant.
  #
  # C'est le geste de la régularisation : au 31 décembre, on rattache à l'année
  # une charge ou un produit qui ne sera payé qu'après (492000, 491000…) ; au
  # 1er janvier, on l'extourne, pour que la facture ou le paiement de l'année
  # suivante ne la compte pas une seconde fois. L'extourne est elle-même une
  # opération diverse, qui garde le lien vers ce qu'elle extourne.
  #
  # Ce n'est pas une contre-passation (`ReverseEntry`) : celle-ci ANNULE une
  # erreur, à la date où on la corrige ; l'extourne ne corrige rien, elle
  # referme une régularisation juste.
  class ExtourneManualEntry
    def initialize(manual_entry:, user: nil, whodunnit: nil)
      @manual_entry = manual_entry
      @entry = manual_entry.journal_entry
      @user = user
      @whodunnit = whodunnit
    end

    # Le premier jour de l'exercice qui suit celui de l'opération.
    def date = @entry.fiscal_year.ends_on + 1

    def run!
      refuse!("Cette opération n'est pas au grand livre.") if @entry.blank?
      refuse!("Une extourne ne s'extourne pas : contre-passe-la si elle est fausse.") if @manual_entry.extourne?
      refuse!("Cette opération est contre-passée : il n'y a plus rien à extourner.") if @entry.reversal.present?
      refuse!("Cette opération est déjà extournée (#{@manual_entry.extourne.reference}).") if @manual_entry.extourne

      PostManualEntry.new(
        legal_entity: @manual_entry.legal_entity, entry_date: date,
        label: "Extourne — #{@manual_entry.label}".first(250),
        reason: "Extourne de #{@entry.reference} (#{@manual_entry.reason})",
        lines: mirrored_lines, user: @user, extourne_of: @entry, whodunnit: @whodunnit
      ).run!
    end

    private

    def mirrored_lines
      @entry.journal_lines.map do |line|
        { account_id: line.general_account_id, debit_cents: line.credit_cents, credit_cents: line.debit_cents,
          third_party_id: line.third_party_id, team_id: line.team_id, label: line.label }
      end
    end

    def refuse!(message) = raise(PostManualEntry::Refused, { "base" => message })
  end
end
