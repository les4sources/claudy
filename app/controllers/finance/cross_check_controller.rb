module Finance
  # Le contrôle croisé (issue #183) : les recettes affectées au journal en
  # regard du chiffre d'affaires des séjours.
  #
  # L'écart n'est PAS une anomalie, et l'écran le dit. Le journal mesure
  # l'argent encaissé et ventilé ; les séjours mesurent ce qui a été facturé.
  # L'écart, c'est ce qui reste à encaisser plus ce qui reste à affecter — deux
  # nombres qu'on affiche plutôt que de laisser croire à une erreur.
  #
  # Les montants des séjours sont LUS, jamais recalculés : `total_amount_cents`
  # est persisté au moment de la vente. Re-coter un vieux séjour donnerait un
  # montant qui n'a jamais été facturé, parce que deux moteurs de prix ont
  # coexisté dans l'application.
  #
  # Écran React (`app/frontend/pages/finance/cross_check/index.tsx`).
  class CrossCheckController < ::InertiaController
    include AccountingReactScreen

    def index
      @month = parsed_month
      @from = @month.beginning_of_month
      @to = @month.end_of_month

      rows = journal_revenue_by_team
      journal_cents = rows.sum { |row| row[:revenue_cents] }
      stays = Stay.where(departure_date: @from..@to)
      stays_cents = stays.sum(:total_amount_cents)
      # Le reste à affecter DU MOIS : rapporter tout l'arriéré à l'écart d'un
      # mois donné ferait accuser ce mois-là d'un retard qui n'est pas le sien.
      pending = CashEntry.pending.in_period(@from, @to)

      render inertia: {
        guide: guide_props,
        month_label: I18n.l(@month, format: "%B %Y"),
        urls: { previous: month_url(@month.prev_month), next: month_url(@month.next_month), unallocated: finance_unallocated_cash_entries_path },
        journal_cents: journal_cents,
        stays: { count: stays.count, cents: stays_cents },
        cashed_cents: Payment.where(created_at: @from.beginning_of_day..@to.end_of_day).where(status: "paid").sum(:amount_cents),
        pending: { count: pending.count, cents: pending.sum(:amount_cents), all_count: CashEntry.pending.count },
        delta_cents: stays_cents - journal_cents,
        rows: rows.map do |row|
          { id: row[:team]&.id, name: row[:team]&.name, revenue_cents: row[:revenue_cents], detail: journal_detail(pole: row[:team]&.id || "aucun") }
        end,
        details: { journal: journal_detail(par: "pole"), stays: amount_detail("sejours", **period), cashed: amount_detail("paiements", **period),
                   pending: amount_detail("tresorerie", statut: "a-affecter", **period) }
      }
    end

    private

    def period = { du: @from.iso8601, au: @to.iso8601 }
    def journal_detail(**filters) = amount_detail("ecritures", classes: "7", sens: "credit", **filters, **period)

    def month_url(date) = finance_cross_check_path(month: date.strftime("%Y-%m"))

    def journal_revenue_by_team
      lignes = JournalLine.joins(:journal_entry, :general_account)
                          .where(journal_entries: { entry_date: @from..@to })
                          .where(general_accounts: { klass: 7 })
                          .where.not(GeneralAccount::APPROPRIATION_SQL)
                          .group(:team_id)
                          .pluck(Arel.sql("team_id, SUM(credit_cents), SUM(debit_cents)"))

      teams = Team.where(id: lignes.map(&:first).compact).index_by(&:id)
      lignes.map do |team_id, credits, debits|
        { team: teams[team_id], revenue_cents: credits.to_i - debits.to_i }
      end.sort_by { |row| row[:team]&.name || "zzz" }
    end

    def parsed_month
      raw = params[:month].presence
      raw ? Date.parse("#{raw}-01") : Date.current.beginning_of_month
    rescue Date::Error
      Date.current.beginning_of_month
    end
  end
end
