module Accounting
  # Les JOURNAUX d'une structure pour un exercice (Michael, 2026-12-22,
  # clôture 2026) : ventes, achats, opérations diverses, à-nouveaux, et un
  # journal PAR COMPTE de banque et de caisse, comme dans Winbooks (TRIODO,
  # EPARGN).
  #
  # Le découpage par compte est une LECTURE : la numérotation reste celle du
  # journal « Banque » (ou « Caisse ») tout entier, aucune référence déjà
  # donnée ne change. Le compte est celui de la ligne de trésorerie d'origine ;
  # sans elle (passation annulée, contre-passation), celui de la première ligne
  # d'écriture posée sur un compte de trésorerie.
  class JournalBook
    TREASURY = %w[bank cash].freeze
    # L'ordre où un comptable les ouvre.
    ORDER = %w[purchases sales bank cash misc opening].freeze

    CASH_ACCOUNT_SQL = <<~SQL.squish.freeze
      CASE WHEN journal_entries.journal IN ('bank', 'cash') THEN COALESCE(
        (SELECT ce.cash_account_id FROM cash_entries ce
          WHERE journal_entries.source_type = 'CashEntry' AND ce.id = journal_entries.source_id),
        (SELECT ca.id FROM journal_lines jl
          JOIN cash_accounts ca ON ca.general_account_id = jl.general_account_id
           AND ca.legal_entity_id = journal_entries.legal_entity_id
           AND (ca.kind = 'cash') = (journal_entries.journal = 'cash')
          WHERE jl.journal_entry_id = journal_entries.id AND jl.deleted_at IS NULL
          ORDER BY jl.id, ca.id LIMIT 1),
        0) END
    SQL

    Journal = Struct.new(:journal, :cash_account_id, :cash_account_name, :entries, :total_cents, keyword_init: true) do
      def key = JournalBook.key_for(journal, cash_account_id)
      def count = entries.size
      def first_date = entries.first&.entry_date
      def last_date = entries.last&.entry_date

      def label
        base = JournalEntry::JOURNAL_LABELS.fetch(journal, journal)
        return base if cash_account_id.nil?

        "#{base} · #{cash_account_name || 'compte inconnu'}"
      end

      # { 1 => 12, 2 => 9 } : combien d'écritures par mois.
      def counts_by_month = entries.map { |e| e.entry_date.beginning_of_month }.tally
    end

    Row = Struct.new(:id, :journal, :cash_account_id, :entry_date, :number, keyword_init: true)

    def self.key_for(journal, cash_account_id) = cash_account_id.nil? ? journal : "#{journal}-#{cash_account_id}"

    attr_reader :fiscal_year

    def initialize(fiscal_year)
      @fiscal_year = fiscal_year
    end

    def journals
      @journals ||= rows.group_by { |r| [r.journal, r.cash_account_id] }.map do |(journal, cash_account_id), entries|
        Journal.new(journal: journal, cash_account_id: cash_account_id, cash_account_name: cash_account_names[cash_account_id],
                    entries: entries, total_cents: entries.sum { |e| debits[e.id].to_i })
      end.sort_by { |j| [ORDER.index(j.journal) || ORDER.size, j.label] }
    end

    def find(key) = journals.find { |j| j.key == key }

    def journal_of(entry) = journals.find { |j| j.entries.any? { |e| e.id == entry.id } }

    # L'écriture d'avant et celle d'après, dans le même journal.
    def neighbours(entry)
      ids = journal_of(entry)&.entries.to_a.map(&:id)
      index = ids.index(entry.id)
      return [nil, nil] if index.nil?

      [(ids[index - 1] if index.positive?), ids[index + 1]]
    end

    # Les numéros qui manquent, par journal : un trou dans la numérotation est
    # la première chose qu'un contrôle regarde.
    def missing_numbers
      @missing_numbers ||= rows.group_by(&:journal).transform_values do |entries|
        numbers = entries.map(&:number)
        (1..numbers.max).to_a - numbers
      end.reject { |_, numbers| numbers.empty? }
    end

    # Les écritures d'un journal, filtrées : `month` (Date) et `query` (mots
    # cherchés dans les libellés, le tiers, le compte, la référence).
    def entries(journal, month: nil, query: nil)
      ids = journal.entries.select { |e| month.nil? || e.entry_date.beginning_of_month == month }.map(&:id)
      scope = JournalEntry.where(id: ids).order(:entry_date, :number)
      query.to_s.split.reduce(scope) { |s, word| matching(s, word) }
    end

    private

    def rows
      @rows ||= JournalEntry.where(fiscal_year_id: @fiscal_year.id).order(:entry_date, :number)
                            .pluck(:id, :journal, Arel.sql(CASH_ACCOUNT_SQL), :entry_date, :number)
                            .map { |id, journal, cash, date, number| Row.new(id: id, journal: journal, cash_account_id: cash, entry_date: date, number: number) }
    end

    def debits
      @debits ||= JournalLine.joins(:journal_entry).where(journal_entries: { fiscal_year_id: @fiscal_year.id })
                             .group(:journal_entry_id).sum(:debit_cents)
    end

    def cash_account_names
      @cash_account_names ||= CashAccount.with_deleted { CashAccount.where(id: rows.filter_map(&:cash_account_id).uniq).pluck(:id, :name).to_h }
    end

    def matching(scope, word)
      line = ["COALESCE(jl.label, '')", "COALESCE(tp.name, '')", "ga.name"].map { |f| "#{AccentFolding.sql(f)} LIKE :p" }
      scope.where(<<~SQL.squish, p: AccentFolding.pattern(word), code: "#{JournalEntry.sanitize_sql_like(word)}%", number: word)
        #{AccentFolding.sql('journal_entries.label')} LIKE :p OR journal_entries.number::text = :number OR EXISTS (
          SELECT 1 FROM journal_lines jl
            JOIN general_accounts ga ON ga.id = jl.general_account_id
            LEFT JOIN third_parties tp ON tp.id = jl.third_party_id
           WHERE jl.journal_entry_id = journal_entries.id AND jl.deleted_at IS NULL
             AND (#{line.join(' OR ')} OR ga.code LIKE :code))
      SQL
    end
  end
end
