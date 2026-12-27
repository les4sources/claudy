module Bookkeeping
  # Les comptes annuels d'un exercice : le bilan, le compte de résultats et
  # l'affectation au schéma abrégé de la BNB. Une rubrique vide des deux côtés
  # se tait, sauf les grands totaux ; avec `detail`, chaque rubrique déplie ses
  # comptes.
  class AnnualAccountsProps < BaseProps
    def initialize(accounts, view:, detail:)
      super(view: view)
      @accounts = accounts
      @year = accounts.fiscal_year
      @detail = detail
    end

    def to_h
      {
        title: "Comptes annuels #{@year.label}",
        entity_name: @year.legal_entity.name,
        schema: @accounts.schema_label,
        period: "du #{long_date(@year.starts_on)} au #{long_date(@year.ends_on)}",
        year_label: @year.label,
        previous_label: @accounts.previous_year&.label,
        warnings: @accounts.warnings,
        balanced: @accounts.balanced?,
        assets_cents: @accounts.total_assets_cents,
        liabilities_cents: @accounts.total_liabilities_cents,
        result_cents: @accounts.result_cents,
        statements: {
          assets: { rows: rows(@accounts.assets), total: total("Total de l’actif (20/58)", @accounts.total_assets_cents, @accounts.previous_total_assets_cents) },
          liabilities: { rows: rows(@accounts.liabilities),
                         total: total("Total du passif (10/49)", @accounts.total_liabilities_cents, @accounts.previous_total_liabilities_cents) },
          income: { rows: rows(@accounts.income_statement), total: nil },
          appropriation: { rows: rows(@accounts.appropriation, detail: false), total: nil }
        },
        urls: {
          csv: view.finance_annual_accounts_path(fiscal_year_id: @year.id, format: :csv),
          export: view.finance_accountant_export_path(fiscal_year_id: @year.id),
          closing: (view.closing_finance_fiscal_year_path(@year) unless @year.closed?)
        }
      }
    end

    private

    def total(label, cents, previous_cents) = { label: label, cents: cents, previous_cents: previous_cents }

    def rows(list, detail: @detail)
      list.reject { |row| row.blank? && row.level.positive? && !row.section? }.map do |row|
        { code: row.code, label: row.label, level: row.level, kind: row.section? ? "section" : (row.total? ? "total" : "line"),
          cents: row.amount_cents, previous_cents: row.previous_cents,
          accounts: detail && !row.section? ? row.accounts.map { |account, now, before| account_row(account, now, before) } : [] }
      end
    end

    def account_row(account, now, before)
      { id: account.id, code: account.code, name: account.name, cents: now, previous_cents: before,
        url: view.finance_ledger_path(general_account_id: account.id, legal_entity_id: @year.legal_entity_id, from: @year.starts_on, to: @year.ends_on) }
    end
  end
end
