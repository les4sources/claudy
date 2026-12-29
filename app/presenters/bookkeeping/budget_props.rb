module Bookkeeping
  # Le budget détaillé d'une structure pour une année (`Finance::BudgetSheet`) :
  # les totaux et les écarts se calculent à l'écran, ils suivent la saisie.
  class BudgetProps < BaseProps
    def initialize(sheet, view:)
      super(view: view)
      @sheet = sheet
    end

    def to_h
      {
        entity_id: @sheet.entity.id, entity_name: @sheet.entity.name, year: @sheet.year,
        draft: @sheet.draft?, reference_label: @sheet.reference_label,
        pending: { count: @sheet.pending_count, cents: @sheet.pending_cents, detail: pending_detail, url: view.finance_unallocated_cash_entries_path },
        groups: @sheet.groups.map { |group| { name: group.name, rows: group.rows.map { |row| row_props(row) } } },
        teams: records(Team.ordered),
        accounts: GeneralAccount.actives.where(klass: BudgetLine::CLASSES).ordered.map { |account| { value: account.id.to_s, label: "#{account.code} #{account.name}" } },
        save_url: view.finance_budget_path(entity_id: @sheet.entity.id, year: @sheet.year)
      }
    end

    private

    def row_props(row)
      { key: row.key, code: row.account.code, name: row.account.name, expense: row.expense?, reference_cents: row.reference_cents, budget_cents: row.budget_cents,
        detail: detail("ecritures", comptes: row.account.id, pole: row.team&.id || "aucun", structures: @sheet.entity.id, sens: ("credit" unless row.expense?),
                                    du: @sheet.reference_period.begin.iso8601, au: @sheet.reference_period.end.iso8601) }
    end

    def pending_detail = detail("tresorerie", statut: "a-affecter", comptes: CashAccount.where(legal_entity_id: @sheet.entity.id).ids)
  end
end
