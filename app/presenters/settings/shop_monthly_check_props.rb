module Settings
  # Le contrôle mensuel des carnets de l'épicerie (epic #359, phase 5) :
  # l'historique, puis un mois. Un écart positif = noté plus que ce qui est entré.
  class ShopMonthlyCheckProps < BaseProps
    def index
      checks = ShopMonthlyCheck.all.to_a
      by_month = checks.group_by(&:period_month)
      current = Date.current.beginning_of_month
      {
        notebooks: ShopMonthlyCheck::CHANNELS.map { |channel| { channel: channel, label: label(channel), total_cents: cumulative(checks, channel) } },
        months: (by_month.keys + [current, current.prev_month]).uniq.sort.reverse.map do |month|
          of_month = (by_month[month] || []).index_by(&:channel)
          { key: param(month), label: month_name(month).capitalize, url: view.shop_monthly_check_path(param(month)),
            checks: ShopMonthlyCheck::CHANNELS.map { |channel| state(of_month[channel]) } }
        end,
        next: { label: month_name(current.prev_month), url: view.shop_monthly_check_path(param(current.prev_month)) },
        consignors_url: view.consignors_path
      }
    end

    def show(month)
      existing = ShopMonthlyCheck.for_month(month).index_by(&:channel)
      {
        month: month_name(month),
        checks: ShopMonthlyCheck::CHANNELS.map do |channel|
          notebook(existing[channel] || ShopMonthlyCheck.new(channel: channel, period_month: month), month)
        end,
        ventilation: ventilation(month),
        cash_counts: CashCount.where(counted_on: month..month.end_of_month).ordered.map do |count|
          { id: count.id, date: long_date(count.counted_on), draft: count.draft?, difference_cents: count.difference_cents.to_i }
        end,
        urls: { index: view.shop_monthly_checks_path, consignors: view.consignors_path, settings: view.shop_settings_path,
                previous: step(month.prev_month), next: step(month.next_month),
                ventilate: view.shop_monthly_check_ventilation_path(param(month)),
                cash_counts: view.finance_cash_counts_path, new_cash_count: view.new_finance_cash_count_path }
      }
    end

    private

    def param(month) = month.strftime("%Y-%m")
    def label(channel) = ShopSetting::NOTEBOOK_LABELS.fetch(channel.to_sym)
    def step(month) = { label: month_name(month), url: view.shop_monthly_check_path(param(month)) }

    # Seuls les mois validés comptent dans le cumul.
    def cumulative(checks, channel)
      checks.select { |check| check.validated? && check.channel == channel }.sum { |check| check.gap_cents.to_i }
    end

    def state(check)
      return { state: "todo" } if check.nil?

      check.draft? ? { state: "draft" } : { state: "validated", gap_cents: check.gap_cents.to_i }
    end

    def notebook(check, month)
      {
        channel: check.channel, label: check.notebook_label, keyword: check.keyword,
        account: ShopSetting.current.revenue_account(check.channel)&.to_s,
        state: state(check.persisted? ? check : nil)[:state], period: check.period_label,
        sheets_total_cents: check.sheets_total_cents, transfer_total_cents: check.transfer_total_cents,
        cash_total_cents: check.cash_total_cents, sheet_numbers: field(check.sheet_numbers), notes: field(check.notes),
        received_cents: check.displayed_bank_received_cents,
        gap_cents: (check.displayed_gap_cents if check.persisted?),
        unmarked_cents: check.unmarked_cents, transfer_gap_cents: check.transfer_gap_cents,
        validated: (validation(check) if check.validated?),
        url: view.shop_monthly_check_notebook_path(param(month), check.channel)
      }
    end

    def validation(check)
      ["Validé le #{long_date(check.validated_at)}", ("par #{check.validated_by.email}" if check.validated_by)].compact.join(" ")
    end

    # La « Caisse épicerie » mélange les trois carnets : les espèces déclarées
    # font la clé de répartition. Claudy propose, un humain valide.
    def ventilation(month)
      service = Shop::VentilateGroceryCash.new(month: month)
      proposals = service.proposals.index_by(&:entry)
      {
        declared: ShopSetting::NOTEBOOKS.map { |notebook| { label: label(notebook), cents: service.declared_cash[notebook] } },
        declared_total_cents: service.declared_total_cents,
        consignors: ConsignmentReport.for_month(month).includes(:consignor, :consignment_report_lines)
                                     .select { |report| report.cash_declared_cents.positive? }
                                     .map { |report| { name: report.consignor.name, cents: report.cash_declared_cents, url: view.finance_consignment_report_path(report) } },
        blocker: service.blocker,
        lines: service.lines.map { |entry| ventilated_line(entry, proposals[entry]) },
        pending: proposals.values.count { |proposal| !proposal.applied? }
      }
    end

    def ventilated_line(entry, proposal)
      {
        id: entry.id, date: long_date(entry.entry_date), label: entry.label, cents: entry.amount_cents,
        url: view.finance_cash_entry_path(entry),
        parts: proposal ? proposal.parts.map { |part| { label: part.label, cents: part.cents } } : [],
        applied: proposal&.applied? || false
      }
    end
  end
end
