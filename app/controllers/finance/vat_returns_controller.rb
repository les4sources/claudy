module Finance
  # Comptabilité › Clôture › TVA (Michael, 2026-12-22) : les déclarations
  # trimestrielles d'une structure assujettie, calculées depuis le grand livre
  # (`Accounting::Vat`). Claudy prépare les grilles et note le dépôt ; il se
  # fait dans Intervat. Écrans React (`app/frontend/pages/finance/vat_returns/`).
  class VatReturnsController < InertiaController
    include AccountingReactScreen
    include VatScreen

    before_action :set_period, only: %i[show create destroy treat]

    def index
      returns = @entity ? VatReturn.where(legal_entity: @entity).chronological.to_a : []
      periods = @entity ? Accounting::Vat::Quarter.of_year(@year).map { |q| Accounting::Vat::Period.new(entity: @entity, quarter: q, returns: returns) } : []

      render inertia: {
        guide: guide_props,
        **vat_scope_props { |entity_id, year| finance_vat_returns_path(legal_entity_id: entity_id, year: year) },
        quarters: periods.map { |period| quarter_props(period) },
        accounts: (@entity && accounts_props(periods))
      }
    end

    def show
      grids = @period.grids
      without = @period.without_document

      render inertia: {
        guide: guide_props,
        **vat_scope_props { |entity_id, year| finance_vat_returns_path(legal_entity_id: entity_id, year: year) },
        quarter: { **quarter_props(@period), range_label: quarter_range(@period.quarter) },
        sections: Accounting::Vat::Grids::SECTIONS.map do |title, numbers|
          { title: title, rows: numbers.reject { |n| grids[n].zero? }.map { |n| { grid: n, label: Accounting::Vat::Grids::LABELS.fetch(n), cents: grids[n], detail: vat_detail(@period, n) } } }
        end,
        due_cents: grids.due_cents,
        deductible_cents: grids.deductible_cents,
        balance_cents: grids.balance_cents,
        negative_grids: grids.negative,
        operations: @period.operations.map { |operation| operation_props(operation, locked: @period.filed?) },
        without_document: without.merge(details: without_document_details),
        filing: filing_props,
        urls: { index: finance_vat_returns_path(legal_entity_id: @entity.id, year: @period.quarter.year), treat: treat_finance_vat_return_path(@period.quarter.key),
                file: finance_vat_return_path(@period.quarter.key) },
        legal_entity_id: @entity.id
      }
    end

    # « J'ai déposé cette déclaration. »
    def create
      attrs = params.fetch(:vat_return, {})
      Accounting::Vat::FileReturn.new(period: @period, user: current_user, declared_cents: attrs[:declared_cents].presence&.to_i,
                                      filed_on: parsed_date(attrs[:filed_on])).run!
      redirect_to period_path, notice: "#{@period.quarter.label} : dépôt noté, les grilles sont figées."
    rescue Accounting::Vat::FileReturn::Refused => e
      redirect_to period_path, alert: e.message
    end

    def destroy
      filed = @period.filed
      if filed.nil? || VatReturn.where(legal_entity: @entity).where("period_start > ?", filed.period_start).exists?
        return redirect_to period_path, alert: "Seul le dernier trimestre déposé se rouvre."
      end

      filed.destroy!
      redirect_to period_path, notice: "#{@period.quarter.label} rouvert : les grilles se recalculent."
    end

    # Donner son régime à une pièce, ou le retirer pour revenir à la règle.
    def treat
      return redirect_to(period_path, alert: "Ce trimestre est déposé : rouvre-le d'abord.") if @period.filed?

      operation = @period.operations.find { |op| op.entry.id == params[:journal_entry_id].to_i }
      return redirect_to(period_path, alert: "Cette pièce n'est pas dans ce trimestre.") if operation.nil?

      value = params[:treatment].presence
      return redirect_to(period_path, alert: "Ce régime n'existe pas pour cette pièce.") if value && !operation.choices.key?(value)

      treatment = VatTreatment.find_or_initialize_by(journal_entry: operation.entry)
      if value
        treatment.update!(treatment: value, user: current_user)
      elsif treatment.persisted?
        treatment.destroy!
      end
      redirect_to period_path, notice: "Régime de #{operation.entry.reference} enregistré."
    end

    private

    def set_period
      quarter = Accounting::Vat::Quarter.parse(params[:key])
      return redirect_to(finance_vat_returns_path, alert: "Ce trimestre n'existe pas.") if quarter.nil? || @entity.nil?

      @year = quarter.year
      @period = Accounting::Vat::Period.new(entity: @entity, quarter: quarter)
    end

    def period_path = finance_vat_return_path(@period.quarter.key, legal_entity_id: @entity.id)

    def quarter_props(period)
      quarter = period.quarter
      grids = period.grids
      filed = period.filed
      {
        key: quarter.key,
        label: quarter.label,
        url: finance_vat_return_path(quarter.key, legal_entity_id: period.entity.id),
        due_label: long_date(quarter.due_on),
        over: quarter.over?,
        started: quarter.starts_on <= Date.current,
        overdue: filed.nil? && quarter.due_on < Date.current,
        due_cents: grids.due_cents,
        deductible_cents: grids.deductible_cents,
        balance_cents: grids.balance_cents,
        details: { due: vat_detail(period, "due"), deductible: vat_detail(period, "deductible"), balance: vat_detail(period, "solde") },
        pending_count: period.pending.size,
        filed_label: (long_date(filed.filed_on) if filed),
        declared_cents: filed&.declared_cents
      }
    end

    # Le grand livre en regard : ce qui a été payé au SPF, ce qui reste dans les
    # comptes 411 et 451.
    def accounts_props(periods)
      as_of = [Date.new(@year, 12, 31), Date.current].min
      accounts = GeneralAccount.with_deleted { GeneralAccount.where("code LIKE '411%' OR code LIKE '451%'").to_a }
      balances = Accounting::Balances.new(@entity).through(as_of, only: accounts.map(&:id))
      paid = JournalLine.joins(:journal_entry)
                        .where(general_account_id: accounts.map(&:id),
                               journal_entries: { legal_entity_id: @entity.id, journal: %w[bank cash], entry_date: Date.new(@year, 1, 1)..as_of })
                        .sum("debit_cents - credit_cents").to_i
      in_books = { codes: "411,451", structures: @entity.id, au: as_of.iso8601 }
      { as_of_label: long_date(as_of), owed_cents: -balances.values.sum, paid_cents: paid, year_cents: periods.sum { |p| p.grids.balance_cents },
        details: { owed: amount_detail("ecritures", **in_books, colonne: "solde", du: "exercice", sens: "credit"),
                   paid: amount_detail("ecritures", **in_books, du: Date.new(@year, 1, 1).iso8601, journaux: "bank,cash") } }
    end

    def vat_detail(period, part) = amount_detail("tva", structure: period.entity.id, trimestre: period.quarter.key, part: part)

    # Payé ou reçu directement en banque ou en caisse, sans facture.
    def without_document_details
      scope = { structures: @entity.id, du: @period.quarter.starts_on.iso8601, au: @period.quarter.ends_on.iso8601, journaux: "bank,cash", vivantes: "1" }
      { purchases: amount_detail("ecritures", codes: "60,61", **scope), sales: amount_detail("ecritures", codes: "70", sens: "credit", **scope) }
    end

    # « d'octobre à décembre 2026 »
    def quarter_range(quarter)
      first = I18n.l(quarter.starts_on, format: "%B")
      "#{first.match?(/\A[ao]/) ? "d'" : 'de '}#{first} à #{I18n.l(quarter.ends_on, format: '%B %Y')}"
    end

    def filing_props
      filed = @period.filed
      if filed
        { filed: true, filed_label: long_date(filed.filed_on), declared_cents: filed.declared_cents, by: filed.user&.display_name,
          reopenable: !VatReturn.where(legal_entity: @entity).where("period_start > ?", filed.period_start).exists? }
      else
        { filed: false, possible: @period.quarter.over? && @period.pending.empty?, today: Date.current.iso8601 }
      end
    end

    def parsed_date(raw)
      raw.present? ? Date.iso8601(raw.to_s) : nil
    rescue Date::Error
      nil
    end
  end
end
