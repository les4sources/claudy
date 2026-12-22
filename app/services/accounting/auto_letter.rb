module Accounting
  # Les lettrages évidents d'un tiers, sans rien demander : tout ce qui reste
  # ouvert quand son total fait zéro ; sinon chaque paire débit / crédit du même
  # montant, par ordre de date. Rend le nombre de lettrages posés.
  class AutoLetter
    def initialize(open_items:, third_party_ids:, user: nil)
      @open_items = open_items
      @third_party_ids = Array(third_party_ids).compact
      @user = user
    end

    def run!
      lines = @open_items.open_lines.where(third_party_id: @third_party_ids)
                         .includes(:general_account, :third_party, journal_entry: :legal_entity)
                         .order("journal_entries.entry_date", :id).to_a
      lines.group_by { |l| [l.third_party_id, l.general_account_id] }.sum { |_, group| letter_group(group) }
    end

    private

    def letter_group(group)
      return 0 if group.size < 2
      return LetterLines.new(lines: group, user: @user).run! && 1 if group.sum(&:signed_cents).zero?

      debits = group.select { |l| l.signed_cents.positive? }
      credits = group.select { |l| l.signed_cents.negative? }
      debits.sum do |debit|
        credit = credits.find { |c| c.amount_cents == debit.amount_cents }
        next 0 unless credit

        credits.delete(credit)
        LetterLines.new(lines: [debit, credit], user: @user).run!
        1
      end
    end
  end
end
