module Bookkeeping
  # Le journal de trésorerie : les lignes d'une période, cherchées et filtrées,
  # et le compteur « À affecter » qui doit tomber à zéro.
  class JournalProps < BaseProps
    def initialize(params:, view:, per_page:)
      super(view: view)
      @per_page = per_page
      @page = params[:page]
      @account = CashAccount.find_by(id: params[:cash_account_id])
      @status = params[:status].presence
      @from = parsed_date(params[:from]) || Date.current.beginning_of_year
      @to = parsed_date(params[:to]) || Date.current.end_of_year
      @query = params[:q].to_s.strip
      # La recherche par montant (Michael, 2026-10-19) se lit en valeur
      # absolue : 45,90 trouve l'entrée comme la sortie.
      @amount = params[:amount].to_s.strip
      @amount_cents = CashEntry.searched_amount_cents(@amount)
    end

    # Le journal se PAGINE (Michael, 2026-09-20) : l'année entière d'un coup
    # pesait 2,7 Mo sur 2026.
    def entries
      @entries ||= scope.paginate(page: @page, per_page: @per_page)
    end

    def to_h(comment_counts:)
      rows = CashEntryProps.new(view: view, comment_counts: comment_counts)
      {
        filter: { q: @query, amount: @amount, cash_account_id: field(@account&.id), status: @status.to_s, from: field(@from), to: field(@to),
                  accounts: records(CashAccount.ordered), statuses: choices(CashEntry::STATUS_LABELS) },
        # Un montant illisible se dit : la recherche l'ignore.
        unreadable_amount: @amount.present? && @amount_cents.nil?,
        searched: [("« #{@query} »" if @query.present?), (view.number_to_currency(@amount_cents / 100.0) if @amount_cents)].compact.to_sentence,
        # Global, pas celui de la page : c'est lui qui doit tomber à zéro.
        pending: { count: CashEntry.pending.count, cents: CashEntry.pending.sum(:amount_cents) },
        days: CashEntryProps.days(entries) { |entry| rows.row(entry) },
        page: { number: entries.current_page, count: entries.total_pages, total: entries.total_entries, per_page: @per_page,
                base_url: "#{view.finance_cash_entries_path(**kept_params)}&page=" },
        urls: { index: view.finance_cash_entries_path, unallocated: view.entity_open_path(view.finance_unallocated_cash_entries_path),
                new: view.entity_open_path(view.new_finance_cash_entry_path),
                clear_search: view.finance_cash_entries_path(**kept_params.except(:q, :amount)) }
      }
    end

    private

    def scope
      scope = CashEntry.ordered.in_period(@from, @to).includes(:cash_account, :cash_allocations)
      scope = scope.where(cash_account_id: @account.id) if @account
      scope = scope.where(status: @status) if @status
      scope = scope.matching(@query) if @query.present?
      scope = scope.amount_between(@amount_cents, @amount_cents) if @amount_cents
      scope
    end

    def kept_params
      { q: @query.presence, amount: @amount.presence, cash_account_id: @account&.id, status: @status, from: @from.iso8601, to: @to.iso8601 }.compact
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end
  end
end
