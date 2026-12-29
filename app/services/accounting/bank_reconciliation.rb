module Accounting
  # Le rapprochement bancaire d'une structure à une date (Michael, 2026-12-22,
  # pour clôturer 2026) : ce que la banque dit du compte, contre ce que le
  # grand livre en dit, et de quoi l'écart est fait.
  #
  # Un rapprochement par compte général de trésorerie (550000, 550002,
  # 570000…) : plusieurs comptes de trésorerie peuvent partager le même. Pour
  # chacun :
  #
  #   solde selon la banque  = le relevé le plus proche de la date (CODA,
  #                            export Beobank, ou comptage validé pour une
  #                            caisse), recalé par les lignes de Claudy entre
  #                            le relevé et la date ;
  #   solde du grand livre   = `Accounting::Balances` au soir de la date.
  #
  # L'écart se décompose en ce qu'un comptable cherche à la main :
  #
  #   * les lignes de l'exercice pas encore passées au grand livre (à affecter,
  #     ou affectées sans écriture) ;
  #   * l'écart d'ouverture : le solde de la banque la veille de l'exercice
  #     contre l'à-nouveau (ou l'historique) du compte ;
  #   * les écritures du compte qui ne viennent d'aucune ligne de banque (OD,
  #     reprises), contre-passations appariées retirées ;
  #   * le reste : des écritures datées hors de l'exercice de leur ligne.
  #
  # Lecture seule : rien n'est écrit. Stripe n'a pas de relevé de solde, il
  # n'est pas rapproché ici.
  class BankReconciliation
    KINDS = %w[bank cash].freeze

    Anchor = Struct.new(:date, :balance_cents, :source, keyword_init: true)

    Other = Struct.new(:journal_entry, :cents, keyword_init: true) do
      def date = journal_entry.entry_date
      def reference = journal_entry.reference
      def label = journal_entry.label
    end

    # Un compte de trésorerie : son point de solde, et son solde à la date.
    Point = Struct.new(:cash_account, :anchor, :cents, keyword_init: true)

    Row = Struct.new(
      :general_account, :cash_accounts, :anchor, :bank_cents, :ledger_cents, :bank_start_cents,
      :opening_cents, :unposted_cents, :unposted_count, :others, :mismatch_cents, :mismatches, :earlier_unposted_count, :points,
      keyword_init: true
    ) do
      def difference_cents = bank_cents.nil? ? nil : bank_cents - ledger_cents
      def opening_gap_cents = bank_start_cents.nil? ? nil : bank_start_cents - opening_cents
      def others_cents = others.sum(&:cents)

      # Ce que les trois explications ne couvrent pas. Zéro quand tout est
      # passé à sa date ; sinon, des lignes passées dans un autre exercice.
      def unexplained_cents
        return nil if bank_cents.nil?

        difference_cents - unposted_cents - opening_gap_cents + others_cents - mismatch_cents
      end

      def reconciled? = !bank_cents.nil? && difference_cents.zero?
      def covered?(date) = anchor.present? && anchor.date >= date
    end

    attr_reader :legal_entity, :date, :fiscal_year

    def initialize(legal_entity:, date:)
      @legal_entity = legal_entity
      @date = date
      @fiscal_year = legal_entity.fiscal_year_for(date)
    end

    def start_date = fiscal_year&.starts_on || date.beginning_of_year

    def rows
      @rows ||= cash_accounts.group_by(&:general_account).sort_by { |account, _| account.code }.map do |account, accounts|
        build_row(account, accounts)
      end
    end

    private

    def cash_accounts
      CashAccount.where(legal_entity: legal_entity, kind: KINDS).includes(:general_account).order(:name).to_a
    end

    def build_row(general_account, accounts)
      ids = accounts.map(&:id)
      entries = CashEntry.where(cash_account_id: ids).where.not(status: "excluded")
      year_entries = entries.where(entry_date: start_date..date)
      posted_ids = JournalEntry.where(source_type: "CashEntry", source_id: year_entries.select(:id)).distinct.pluck(:source_id)
      unposted = year_entries.where.not(id: posted_ids)
      year_sum = year_entries.sum(:amount_cents).to_i

      anchors = accounts.map { |account| anchor_for(account) }
      points = anchors.all? ? accounts.zip(anchors).map { |account, anchor| Point.new(cash_account: account, anchor: anchor, cents: bank_at(account, anchor)) } : []
      bank = anchors.all? ? points.sum(&:cents) : nil

      ledger = Balances.new(legal_entity).through(date, only: [general_account.id])[general_account.id].to_i
      year_lines = JournalLine.joins(:journal_entry)
                              .where(general_account_id: general_account.id, journal_entries: { legal_entity_id: legal_entity.id })
                              .where(journal_entries: { entry_date: start_date..date })
      year_lines = year_lines.where.not(journal_entry_id: Balances.opening_entries(fiscal_year).select(:id)) if fiscal_year
      in_year = year_lines.sum("journal_lines.debit_cents - journal_lines.credit_cents").to_i

      from_lines_scope = year_lines.where(journal_entries: { source_type: "CashEntry", source_id: entries.select(:id) })
      from_lines = from_lines_scope.sum("journal_lines.debit_cents - journal_lines.credit_cents").to_i
      posted_amount = year_entries.where(id: posted_ids).sum(:amount_cents).to_i

      Row.new(
        general_account: general_account, cash_accounts: accounts,
        anchor: anchors.compact.max_by(&:date),
        bank_cents: bank, ledger_cents: ledger,
        bank_start_cents: bank && bank - year_sum,
        opening_cents: ledger - in_year,
        unposted_cents: unposted.sum(:amount_cents).to_i, unposted_count: unposted.count,
        others: others(year_lines.where.not(id: from_lines_scope.select(:id))),
        mismatch_cents: posted_amount - from_lines, points: points,
        mismatches: posted_amount == from_lines ? [] : mismatches(year_entries.where(id: posted_ids), from_lines_scope),
        earlier_unposted_count: entries.where(entry_date: ...start_date)
                                       .where.not(id: JournalEntry.where(source_type: "CashEntry").select(:source_id)).count
      )
    end

    # [[ligne de banque, ce qui manque à son écriture]] : les lignes passées
    # pour un autre montant que le leur.
    def mismatches(posted, lines)
      booked = lines.group("journal_entries.source_id").sum("journal_lines.debit_cents - journal_lines.credit_cents")
      amounts = posted.pluck(:id, :amount_cents).to_h
      gaps = (amounts.keys | booked.keys).index_with { |id| amounts[id].to_i - booked[id].to_i }.reject { |_, cents| cents.zero? }
      CashEntry.where(id: gaps.keys).order(:entry_date, :id).map { |entry| [entry, gaps[entry.id]] }
    end

    # Les écritures du compte qui ne viennent d'aucune ligne de banque, une par
    # écriture ; une écriture et sa contre-passation, toutes deux dans la
    # période, s'annulent et disparaissent.
    def others(lines)
      sums = lines.group(:journal_entry_id).sum("journal_lines.debit_cents - journal_lines.credit_cents")
      journal_entries = JournalEntry.where(id: sums.keys).index_by(&:id)
      paired = journal_entries.values.filter_map(&:reversal_of_id).select { |id| journal_entries.key?(id) }.to_set
      sums.filter_map do |id, cents|
        entry = journal_entries[id]
        next if cents.to_i.zero? || paired.include?(id) || paired.include?(entry.reversal_of_id)

        Other.new(journal_entry: entry, cents: cents.to_i)
      end.sort_by { |other| [other.date, other.journal_entry.id] }
    end

    # Le point de solde le plus proche de la date : le nouveau solde d'un relevé
    # (ou un comptage validé de la caisse). À distance égale, celui d'après :
    # il ne dépend que de lignes déjà passées par la banque.
    def anchor_for(account)
      candidates =
        if account.kind == "bank"
          CodaStatement.where(cash_account_id: account.id).where.not(new_balance_date: nil).ordered.map do |statement|
            Anchor.new(date: statement.new_balance_date, balance_cents: statement.new_balance_cents,
                       source: statement.sequence_number == "xlsx" ? "export Beobank" : "relevé #{statement.label}")
          end
        else
          CashCount.validated.where(cash_account_id: account.id).ordered.map do |count|
            Anchor.new(date: count.counted_on, balance_cents: count.counted_cents, source: "comptage")
          end
        end
      candidates.min_by { |anchor| [(anchor.date - date).abs, anchor.date >= date ? 0 : 1] }
    end

    # Le solde de la banque à la date : le point de solde, plus (ou moins) les
    # lignes de Claudy entre lui et la date.
    def bank_at(account, anchor)
      entries = CashEntry.where(cash_account_id: account.id).where.not(status: "excluded")
      if anchor.date <= date
        anchor.balance_cents + entries.where(entry_date: (anchor.date + 1)..date).sum(:amount_cents).to_i
      else
        anchor.balance_cents - entries.where(entry_date: (date + 1)..anchor.date).sum(:amount_cents).to_i
      end
    end
  end
end
