module Bookkeeping
  # Les règles d'affectation : ce que chacune reconnaît, ce qu'elle propose, et
  # comment ses propositions sont reçues.
  class AllocationRuleProps < BaseProps
    def index(rules)
      waiting = waiting_confidences
      {
        rules: rules.map { |rule| row(rule).merge(waiting: waiting.fetch(rule.id, [])) },
        pending_count: AllocationSuggestion.pending.count,
        urls: { new: view.new_finance_allocation_rule_path, queue: view.finance_unallocated_cash_entries_path,
                bulk: view.bulk_finance_allocation_suggestions_path }
      }
    end

    def form(rule)
      {
        rule: %i[label position confidence counterparty_iban counterparty_name_contains communication_contains direction cash_account_id
                 general_account_id legal_entity_id team_id event_id]
          .index_with { |name| field(rule.public_send(name)) }
          .merge(active: rule.active?, min_amount_cents: rule.min_amount_cents, max_amount_cents: rule.max_amount_cents),
        title: rule.label_was,
        directions: choices(AllocationRule::DIRECTION_LABELS),
        cash_accounts: records(CashAccount.ordered),
        accounts: records_with(rule.general_account, GeneralAccount.actives.ordered, :to_s),
        entities: records_with(rule.legal_entity, LegalEntity.actives.ordered),
        teams: records(Team.ordered),
        events: events(rule.event),
        urls: { index: view.finance_allocation_rules_path, rule: (view.finance_allocation_rule_path(rule) if rule.persisted?) }
      }
    end

    private

    def row(rule)
      { id: rule.id, position: rule.position, label: rule.label, active: rule.active?, criteria: criteria(rule),
        general_account: rule.general_account.to_s, team_name: rule.team&.name, confidence: rule.confidence,
        accepted_count: rule.accepted_count, rejected_count: rule.rejected_count,
        urls: { edit: view.edit_finance_allocation_rule_path(rule), move: view.move_finance_allocation_rule_path(rule) } }
    end

    def criteria(rule)
      euros = ->(cents) { Money.new(cents, "EUR").format }
      [
        ("IBAN #{rule.counterparty_iban}" if rule.counterparty_iban.present?),
        ("tiers contient « #{rule.counterparty_name_contains} »" if rule.counterparty_name_contains.present?),
        ("communication contient « #{rule.communication_contains} »" if rule.communication_contains.present?),
        ("code transaction #{rule.transaction_code}" if rule.transaction_code.present?),
        (rule.direction_label.downcase if rule.direction.present?),
        ("au moins #{euros.call(rule.min_amount_cents)}" if rule.min_amount_cents),
        ("au plus #{euros.call(rule.max_amount_cents)}" if rule.max_amount_cents),
        ("compte #{rule.cash_account.name}" if rule.cash_account)
      ].compact
    end

    # Par règle, la confiance de chaque proposition qui attend : de quoi dire
    # combien de lignes un seuil touchera AVANT de l'appliquer. Le même périmètre
    # que `Finance::BulkAcceptSuggestions`.
    def waiting_confidences
      AllocationSuggestion.pending.where.not(allocation_rule_id: nil).where(cash_entry_id: CashEntry.pending.select(:id))
                          .pluck(:allocation_rule_id, :confidence)
                          .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
    end

    def events(current)
      recent = Event.where("starts_at >= ?", 18.months.ago).order(starts_at: :desc).to_a
      (recent | [current].compact).map { |event| { value: event.id.to_s, label: "#{event.name}, #{long_date(event.starts_at.to_date)}" } }
    end
  end
end
