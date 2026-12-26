module RecurringCharges
  # Les charges posées une fois et générées chaque mois
  # (`finance/recurring_charges/*`) : la liste, le formulaire, et l'aperçu d'un
  # mois avant de l'écrire.
  class PageProps
    # Les mois proposés à la génération, autour du mois courant. Au-delà, on
    # avance d'un mois à la fois depuis l'aperçu.
    MONTHS = (-12..2)

    def initialize(view:)
      @view = view
    end

    def index(charges, month:)
      {
        charges: charges.map { |charge| charge_props(charge) },
        month: month_value(month),
        months: (MONTHS.map { |offset| Date.current.beginning_of_month >> offset } | [month]).sort.reverse.map do |date|
          { value: month_value(date), label: month_name(date) }
        end,
        urls: { new: view.new_finance_recurring_charge_path, preview: view.preview_finance_recurring_charges_path }
      }
    end

    def form(charge)
      {
        charge: {
          label: charge.label.to_s, applies_to: charge.applies_to, member_account_id: charge.member_account_id.to_s, basis: charge.basis,
          flow: charge.flow.to_s, amount_cents: charge.amount_cents, rate_key: charge.rate_key.to_s, split_rate_key: charge.split_rate_key.to_s,
          split_label: charge.split_label.to_s, starts_on: charge.starts_on&.iso8601.to_s, ends_on: charge.ends_on&.iso8601.to_s, active: charge.active?
        },
        title: charge.label_was,
        scopes: options(RecurringCharge::SCOPES, RecurringCharge::SCOPE_LABELS),
        bases: options(RecurringCharge::BASES, RecurringCharge::BASIS_LABELS),
        flows: options(AccountEntry::FLOWS, AccountEntry::FLOW_LABELS),
        accounts: MemberAccount.ordered.map { |account| { value: account.id.to_s, label: "#{account.name} (#{account.code})" } },
        rates: Rate.ordered.map { |rate| { value: rate.key, label: [rate.label.presence, rate.key].compact.join(" · ") } },
        urls: { index: view.finance_recurring_charges_path, update: (view.finance_recurring_charge_path(charge) if charge.persisted?) }
      }
    end

    # `report` : le `Finance::GenerateRecurringCharges` à blanc.
    def preview(report, month:)
      {
        month: month_name(month).downcase,
        created: report.created.each_with_index.map do |line, index|
          { key: index, account: account_name(line), label: line[:label], basis: line[:charge].basis_label, amount_cents: line[:amount_cents] }
        end,
        total_cents: report.total_cents,
        existing: report.existing.each_with_index.map { |line, index| { key: index, label: line[:charge].label, account: account_name(line) } },
        skipped: report.skipped.each_with_index.map { |line, index| { key: index, label: line[:charge].label, reason: line[:reason] } },
        previous: month_link(month << 1),
        next: month_link(month >> 1),
        urls: { index: view.finance_recurring_charges_path, generate: view.generate_finance_recurring_charges_path(month: month_value(month)) }
      }
    end

    private

    attr_reader :view

    def charge_props(charge)
      {
        id: charge.id, label: charge.label, active: charge.active?, basis: charge.basis_label,
        split: (charge.split_label.presence || "part séparée" if charge.split_rate_key.present?),
        rate_key: charge.rate_key.presence,
        target: charge.scoped? ? charge.scope_label : charge.member_account&.name,
        target_count: (charge.target_accounts.size if charge.scoped?),
        amount_cents: charge.unit_amount_cents_on(Date.current),
        period: period(charge), url: view.edit_finance_recurring_charge_path(charge)
      }
    end

    def period(charge)
      from = long_date(charge.starts_on)
      charge.ends_on ? "Du #{from} au #{long_date(charge.ends_on)}" : "Depuis le #{from}"
    end

    def account_name(line) = (line[:account] || line[:charge].member_account)&.name
    def month_link(month) = { label: month_name(month), url: view.preview_finance_recurring_charges_path(month: month_value(month)) }
    def month_value(month) = month.strftime("%Y-%m")
    def month_name(month) = I18n.l(month, format: "%B %Y").upcase_first
    def options(values, labels) = values.map { |value| { value: value, label: labels.fetch(value, value) } }
    def long_date(date) = I18n.l(date, format: "%-d %B %Y")
  end
end
