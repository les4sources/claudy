module Accounting
  # Les comptes de régularisation (490 à 493) de l'à-nouveau de l'exercice qui
  # couvre `date`, en miroir : la première moitié de leur extourne. La
  # contrepartie (le produit, la charge d'origine) n'est pas dans l'à-nouveau :
  # c'est à la personne de la donner. Rien quand l'exercice est clôturé.
  class OpeningRegularisations
    PREFIXES = %w[490 491 492 493].freeze

    Line = Data.define(:account_id, :third_party_id, :debit_cents, :credit_cents)

    attr_reader :fiscal_year

    def initialize(entity:, date:)
      @fiscal_year = entity.fiscal_year_for(date)
    end

    def date = fiscal_year&.starts_on

    def lines
      return [] if fiscal_year.blank? || fiscal_year.closed?

      JournalLine.joins(:general_account)
                 .where(journal_entry_id: Balances.opening_entries(fiscal_year).select(:id))
                 .where("general_accounts.code LIKE ANY (ARRAY[?])", PREFIXES.map { |p| "#{p}%" })
                 .group(:general_account_id, :third_party_id)
                 .sum("journal_lines.debit_cents - journal_lines.credit_cents")
                 .filter_map do |(account_id, third_party_id), sum|
        cents = sum.to_i
        next if cents.zero?

        Line.new(account_id: account_id, third_party_id: third_party_id, debit_cents: [-cents, 0].max, credit_cents: [cents, 0].max)
      end
    end
  end
end
