module AccountStatements
  # Les décomptes mensuels (`finance/statements#index`) : les comptes à qui en
  # émettre un, et ceux du mois déjà émis.
  class PageProps
    MONTHS = 24
    STATUS_KINDS = { "issued" => "todo", "sent" => "wait", "settled" => "ok" }.freeze

    def initialize(view:)
      @view = view
    end

    # `bar_missing` : les comptes dont la feuille de bar n'est sans doute pas
    # encore saisie.
    def index(month:, statements:, candidates:, bar_missing:, month_over:, include_zero:)
      {
        month: month_value(month),
        month_name: month_name(month),
        opens_on: ("1er #{I18n.l(month >> 1, format: '%B')}" unless month_over),
        months: month_options(month),
        include_zero: include_zero,
        candidates: candidates.map { |account| candidate_props(account, bar_missing) },
        statements: statements.map { |statement| statement_props(statement) },
        urls: { index: view.finance_statements_path, issue: view.issue_finance_statements_path(month: month_value(month)) }
      }
    end

    private

    attr_reader :view

    def candidate_props(account, bar_missing)
      { id: account.id, name: account.name, code: account.code, balance_cents: account.balance_cents, bar_missing: bar_missing.include?(account.id),
        url: view.finance_account_path(account) }
    end

    def statement_props(statement)
      gap = statement.ledger_gap_cents
      {
        id: statement.id, account: statement.member_account.name, code: statement.member_account.code,
        account_url: view.finance_account_path(statement.member_account),
        status: { kind: STATUS_KINDS.fetch(statement.status, "wait"), label: statement.status_label }, reminders: statement.reminders_count.to_i,
        opening_cents: statement.opening_balance_cents, moves_cents: statement.debits_cents + statement.credits_cents,
        closing_cents: statement.closing_balance_cents,
        # Des lignes du mois, ou d'avant, arrivées après l'émission.
        ledger_cents: (statement.ledger_balance_cents unless gap.zero?),
        sent: statement.sent_at.present?, settled: statement.settled?, regenerable: statement.regenerable?,
        urls: {
          public: view.public_statement_path(statement.token), send: view.send_email_finance_statement_path(statement),
          remind: view.remind_finance_statement_path(statement), regenerate: view.regenerate_finance_statement_path(statement),
          settle: view.mark_settled_finance_statement_path(statement), cancel: view.cancel_finance_statement_path(statement)
        }
      }
    end

    def month_options(month)
      current = Date.current.beginning_of_month
      ((0...MONTHS).map { |offset| current << offset } | [month]).sort.reverse
                                                                 .map { |date| { value: month_value(date), label: month_name(date).upcase_first } }
    end

    def month_value(month) = month.strftime("%Y-%m")
    def month_name(month) = I18n.l(month, format: "%B %Y")
  end
end
