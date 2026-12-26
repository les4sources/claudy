module Bookkeeping
  # Les charges fixes (2026-09-30) : ce que la maison paie à date fixe, écrit une
  # fois pour que la trésorerie le projette.
  class RecurringExpenseProps < BaseProps
    def index(entity:)
      scope = RecurringExpense.ordered.includes(:third_party, :legal_entity)
      expenses = (entity ? scope.where(legal_entity: entity) : scope).to_a
      prefill = entity ? { recurring_expense: { legal_entity_id: entity.id } } : {}
      {
        expenses: expenses.map { |expense| row(expense) },
        yearly_cents: expenses.select(&:active?).sum(&:yearly_cents),
        entity_name: entity&.name,
        urls: { new: view.new_finance_recurring_expense_path(prefill), treasury: view.finance_treasury_path }
      }
    end

    def form(expense)
      {
        expense: %i[label legal_entity_id third_party_id general_account_id frequency first_due_on ends_on notes]
          .index_with { |name| field(expense.public_send(name)) }.merge(amount_cents: expense.amount_cents, active: expense.active?),
        title: expense.label_was,
        entities: records(LegalEntity.actives.ordered),
        suppliers: records(ThirdParty.actives.suppliers.ordered),
        accounts: records(GeneralAccount.actives.in_class(6).ordered, :to_s),
        frequencies: choices(RecurringExpense::FREQUENCY_LABELS),
        urls: { index: view.finance_recurring_expenses_path, update: (view.finance_recurring_expense_path(expense) if expense.persisted?) }
      }
    end

    private

    def row(expense)
      { id: expense.id, label: expense.label, active: expense.active?, amount_cents: expense.amount_cents, yearly_cents: expense.yearly_cents,
        sub: [expense.third_party&.name, expense.legal_entity.name].compact.join(" · "), frequency: expense.frequency_label,
        next_due: long_date(expense.next_due_on), url: view.edit_finance_recurring_expense_path(expense) }
    end
  end
end
