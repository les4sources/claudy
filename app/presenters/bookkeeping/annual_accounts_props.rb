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
        previous_approved: @accounts.previous_approved?,
        warnings: @accounts.warnings,
        # Les comptes approuvés se montrent tels quels, équilibrés ou non : l'écart est dans `warnings`.
        balanced: @accounts.approved? || @accounts.balanced?,
        approval: approval,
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
          csv: view.finance_annual_accounts_path(fiscal_year_id: @year.id, lecture: ("grand_livre" if ledger_reading?), format: :csv),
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
        details: over_years { |year| account_detail(year, account, year == @year ? now : before, credit: credit) },
        url: view.finance_ledger_path(general_account_id: account.id, legal_entity_id: @year.legal_entity_id, from: @year.starts_on, to: @year.ends_on) }
    end

    # Un compte s'ouvre sur ses écritures ; approuvé, sur ce que le grand livre
    # en dit et sur ce qui lui manque.
    def account_detail(year, account, cents, credit:)
      ledger = year_detail(year, comptes: account.id, colonne: "solde", sens: ("credit" if credit))
      gap = @accounts.gap_for(year)
      return ledger if gap.nil?

      booked = gap.ledger_cents(account) * (credit ? -1 : 1)
      approved_detail("#{account.code} #{account.name}, approuvé en #{year.label}", cents.to_i, booked, ledger)
    end

    def approved_detail(title, approved, booked, ledger)
      parts(title, [(part("Au grand livre de Claudy", booked, detail: ledger) unless booked.zero?),
                    (part("Dans les comptes approuvés, pas au grand livre", approved - booked) unless approved == booked)])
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
        over_years { |year| year_detail(year, classes: "6,7", affectation: "1", sens: "credit", par: "compte") unless @accounts.gap_for(year) }
      when :prior_unappropriated
        over_years do |year|
          unless @accounts.gap_for(year)
            detail("ecritures", classes: "6,7", affectation: "1", sens: "credit", par: "compte", structures: year.legal_entity_id,
                                du: first_day.iso8601, au: (year.starts_on - 1).iso8601)
          end
        end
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
      retained = @accounts.liabilities.find { |row| row.key == :retained }
      balance = retained&.public_send(now ? :amount_cents : :previous_cents).to_i
      before = @accounts.appropriation[1].public_send(now ? :amount_cents : :previous_cents).to_i
      return approved_retained_detail(year, retained, before - balance, now: now) if @accounts.gap_for(year)

      url = year_detail(year, codes: "14", colonne: "solde", sens: "credit")
      return url if balance == before

      parts("Résultat reporté de l'exercice précédent",
            [part("Résultat reporté au #{long_date(year.ends_on)}", balance, detail: url),
             part("Affecté à la clôture, à retrancher", before - balance, minus: true,
                  detail: year_detail(year, codes: "14", journaux: "misc", cloture: year.id, sens: "credit"))])
    end

    # Aux comptes approuvés, le 14 porte déjà le résultat de l'année.
    def approved_retained_detail(year, retained, result, now:)
      return if retained.nil?

      accounts = retained.accounts.filter_map do |account, current, previous|
        cents = (now ? current : previous).to_i
        part("#{account.code} #{account.name}", cents, detail: account_detail(year, account, cents, credit: true)) unless cents.zero?
      end
      parts("Résultat reporté de l'exercice précédent", [*accounts, part("Résultat de #{year.label}, déjà compris dedans", result)])
    end

    # --- Comptes approuvés ou grand livre -----------------------------------

    def ledger_reading? = !@accounts.approved? && @year.approved_statement.present?

    # Ce que la page dit des comptes approuvés de l'exercice, et ce qui les
    # sépare du grand livre. `nil` : l'exercice n'en a pas d'enregistrés.
    def approval
      statement = @year.approved_statement
      return if statement.nil?

      gap = @accounts.gap_for(@year) || Accounting::ApprovedGap.new(statement)
      {
        source: statement.source, approved_on: long_date(statement.approved_on), note: statement.note, reading: @accounts.approved?,
        approved_result_cents: gap.approved_result_cents, ledger_result_cents: gap.ledger_result_cents, result_gap_cents: gap.result_gap_cents,
        ledger_result_detail: year_detail(@year, classes: "6,7", sens: "credit", par: "compte"),
        income: gap_rows(gap.income_rows, credit: true), balance: (gap_rows(gap.balance_rows, credit: false) if statement.balance_sheet?),
        urls: { approved: reading_url(nil), ledger: reading_url("grand_livre") }
      }
    end

    def reading_url(reading)
      view.finance_annual_accounts_path(fiscal_year_id: @year.id, detail: ("1" if @detail), lecture: reading)
    end

    # Au résultat, un produit en positif et une charge en négatif ; au bilan,
    # l'actif en positif et le passif en négatif.
    def gap_rows(rows, credit:)
      sign = credit ? -1 : 1
      rows.map do |row|
        account = row.account
        approved, booked = [row.approved_cents, row.ledger_cents].map { |cents| cents * sign }
        ledger = year_detail(@year, comptes: account.id, colonne: "solde", sens: ("credit" if credit))
        { id: account.id, code: account.code, name: account.name, approved_cents: approved, ledger_cents: booked, gap_cents: approved - booked,
          details: { approved: approved_detail("#{account.code} #{account.name}, approuvé en #{@year.label}", approved, booked, ledger), ledger: ledger,
                     gap: parts("Écart sur #{account.code} #{account.name}",
                                [part("Comptes approuvés", approved), part("Grand livre de Claudy, à retrancher", -booked, minus: true, detail: ledger)]) } }
      end
    end
  end
end
