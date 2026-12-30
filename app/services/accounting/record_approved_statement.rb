module Accounting
  # Enregistre les comptes approuvés d'un exercice CLÔTURÉ. Ne passe aucune
  # écriture et ne change aucun solde du grand livre ; un enregistrement
  # précédent est remplacé, et gardé en base.
  #
  # Le bilan attendu est celui d'APRÈS l'affectation : le résultat de l'année y
  # est déjà, dans un compte 14.
  class RecordApprovedStatement
    class Refused < StandardError; end

    # `balances` : { GeneralAccount => centimes }, débit positif.
    def initialize(fiscal_year:, balances:, source:, approved_on: nil, note: nil)
      @fiscal_year = fiscal_year
      @balances = balances.reject { |_, cents| cents.zero? }
      @source = source
      @approved_on = approved_on
      @note = note
    end

    def run!
      refuse!
      ApplicationRecord.transaction do
        @fiscal_year.lock!
        @fiscal_year.approved_statement&.soft_delete!
        statement = ApprovedStatement.create!(fiscal_year: @fiscal_year, source: @source, approved_on: @approved_on, note: @note.presence)
        @balances.each { |account, cents| statement.approved_balances.create!(general_account: account, balance_cents: cents) }
        @fiscal_year.reset_approved_statement
        statement
      end
    end

    private

    def refuse!
      raise Refused, "L'exercice #{@fiscal_year.label} est ouvert : ses comptes se lisent au grand livre, ils ne sont pas encore approuvés." unless @fiscal_year.closed?
      raise Refused, "Donne la source de ces comptes (« Winbooks »)." if @source.blank?
      raise Refused, "Aucun solde à enregistrer." if @balances.empty?

      appropriation = @balances.keys.select(&:appropriation?)
      return if appropriation.empty?

      raise Refused, "Les comptes 69 et 79 affectent le résultat, ils n'en font pas partie : retire #{appropriation.map(&:code).join(', ')}."
    end
  end
end
