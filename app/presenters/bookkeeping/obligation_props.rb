module Bookkeeping
  # Les règles de l'échéancier : la liste par structure et le formulaire.
  class ObligationProps < BaseProps
    def index
      next_deadlines = ComplianceDeadline.outstanding.ordered.includes(:compliance_obligation).group_by(&:compliance_obligation_id)
                                         .transform_values(&:first)
      sorted = ComplianceObligation.includes(:legal_entity, :responsible_user).ordered
                                   .sort_by { |obligation| [obligation.legal_entity.name, obligation.active? ? 0 : 1, obligation.title] }
      {
        groups: sorted.group_by(&:legal_entity).map do |entity, obligations|
          { id: entity.id, name: entity.name, rows: obligations.map { |obligation| row(obligation, next_deadlines[obligation.id]) } }
        end,
        urls: { deadlines: view.finance_compliance_deadlines_path, new: view.new_finance_compliance_obligation_path }
      }
    end

    def form(obligation)
      {
        obligation: %i[title legal_entity_id frequency first_due_on ends_on covers responsible_user_id instructions]
          .index_with { |name| field(obligation.public_send(name)) }.merge(payment: obligation.payment?, active: obligation.active?),
        title: obligation.title_was,
        entities: records(LegalEntity.ordered),
        frequencies: choices(ComplianceObligation::FREQUENCY_LABELS),
        covers: choices(ComplianceObligation::COVERS_LABELS.transform_values(&:upcase_first)),
        people: records(User.all.sort_by { |user| I18n.transliterate(user.display_name.downcase) }, :display_name),
        urls: { deadlines: view.finance_compliance_deadlines_path, index: view.finance_compliance_obligations_path,
                update: (view.finance_compliance_obligation_path(obligation) if obligation.persisted?) }
      }
    end

    private

    def row(obligation, deadline)
      {
        id: obligation.id, title: obligation.title, active: obligation.active?, payment: obligation.payment?,
        frequency: obligation.frequency_label, reminders: obligation.responsible_user&.display_name || "destinataires comptables",
        url: view.edit_finance_compliance_obligation_path(obligation),
        next: deadline && { label: [deadline.period_label, long_date(deadline.due_on)].compact.join(" · "), late: deadline.overdue?,
                            url: view.finance_compliance_deadline_path(deadline) }
      }
    end
  end
end
