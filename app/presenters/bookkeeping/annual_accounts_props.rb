module Bookkeeping
  # Les comptes annuels d'un exercice : le bilan, le compte de résultats et
  # l'affectation au schéma abrégé de la BNB. Une rubrique vide des deux côtés
  # se tait, sauf les grands totaux ; avec `detail`, chaque rubrique déplie ses
  # comptes. Tout montant s'ouvre : un total sur ses rubriques (la page les a),
  # une rubrique sur ses comptes, un compte sur ses écritures.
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
        show_accounts: @detail,
        statements: {
          assets: { rows: rows(@accounts.assets), total: total("Total de l’actif (20/58)", @accounts.total_assets_cents, @accounts.previous_total_assets_cents) },
          liabilities: { rows: rows(@accounts.liabilities),
                         total: total("Total du passif (10/49)", @accounts.total_liabilities_cents, @accounts.previous_total_liabilities_cents) },
          income: { rows: rows(@accounts.income_statement), total: nil },
          appropriation: { rows: appropriation_rows, total: nil }
        },
        urls: {
          csv: view.finance_annual_accounts_path(fiscal_year_id: @year.id, format: :csv),
          export: view.finance_accountant_export_path(fiscal_year_id: @year.id),
          minutes: view.entity_open_path(view.new_finance_annual_minute_path(fiscal_year_id: @year.id)),
          closing: (view.entity_open_path(view.closing_finance_fiscal_year_path(@year)) unless @year.closed?)
        }
      }
    end

    private

    def total(label, cents, previous_cents) = { label: label, cents: cents, previous_cents: previous_cents }

    def rows(list)
      list.reject { |row| row.blank? && row.level.positive? && !row.section? }.map do |row|
        { code: row.code, label: row.label, level: row.level, kind: row.section? ? "section" : (row.total? ? "total" : "line"),
          key: row.key, cents: row.amount_cents, previous_cents: row.previous_cents, charge: charge?(row),
          details: calculated(row.key), accounts: row.accounts.map { |account, now, before| account_row(account, now, before, credit: credit?(row.key, account)) } }
      end
    end

    # Une charge se retranche des totaux qui la suivent.
    def charge?(row) = Accounting::AnnualAccounts::CHARGE_KEYS.include?(row.key) || row.code == "65/66B"

    def account_row(account, now, before, credit:)
      { id: account.id, code: account.code, name: account.name, cents: now, previous_cents: before,
        details: over_years { |year| year_detail(year, comptes: account.id, colonne: "solde", sens: ("credit" if credit)) },
        url: view.finance_ledger_path(general_account_id: account.id, legal_entity_id: @year.legal_entity_id, from: @year.starts_on, to: @year.ends_on) }
    end

    # Le côté où la rubrique se lit en positif : une charge et l'actif au
    # débit, un produit et le passif au crédit.
    def credit?(key, account)
      return Accounting::AnnualAccounts::CHARGE_KEYS.exclude?(key) if account.klass >= 6

      !Accounting::AnnualAccounts.asset?(key)
    end

    # { now:, previous: } : la même lecture sur l'exercice et sur le précédent.
    def over_years = { now: yield(@year), previous: (yield(@accounts.previous_year) if @accounts.previous_year) }

    def year_detail(year, **filters)
      detail("ecritures", **filters, structures: year.legal_entity_id, du: year.starts_on.iso8601, au: year.ends_on.iso8601)
    end

    # Les rubriques calculées n'ont pas de compte : elles s'ouvrent sur les
    # charges et produits eux-mêmes.
    def calculated(key)
      case key
      when :current_result
        over_years { |year| year_detail(year, classes: "6,7", affectation: "1", sens: "credit", par: "compte") }
      when :prior_unappropriated
        over_years { |year| detail("ecritures", classes: "6,7", affectation: "1", sens: "credit", par: "compte", structures: year.legal_entity_id,
                                                du: first_day.iso8601, au: (year.starts_on - 1).iso8601) }
      end
    end

    def first_day = @first_day ||= JournalEntry.where(legal_entity_id: @year.legal_entity_id).minimum(:entry_date) || @year.starts_on

    # L'affectation : la page ouvre le résultat comme au compte de résultats.
    # Le résultat reporté AVANT est le 14 de fin d'exercice moins ce que la
    # clôture y a versé.
    def appropriation_rows
      keys = %w[result_to_appropriate retained_before to_retain]
      rows(@accounts.appropriation).each_with_index.map do |row, index|
        row.merge(key: keys.fetch(index), details: (over_years { |year| retained_detail(year) } if keys[index] == "retained_before"))
      end
    end

    def retained_detail(year)
      now = year == @year
      balance = @accounts.liabilities.find { |row| row.key == :retained }&.public_send(now ? :amount_cents : :previous_cents).to_i
      before = @accounts.appropriation[1].public_send(now ? :amount_cents : :previous_cents).to_i
      url = year_detail(year, codes: "14", colonne: "solde", sens: "credit")
      return url if balance == before

      parts("Résultat reporté de l'exercice précédent",
            [part("Résultat reporté au #{long_date(year.ends_on)}", balance, detail: url),
             part("Affecté à la clôture, à retrancher", before - balance, minus: true,
                  detail: year_detail(year, codes: "14", journaux: "misc", cloture: year.id, sens: "credit"))])
    end
  end
end
