module Finance
  # Comptabilité › Livres › Journaux (Michael, 2026-12-22, clôture 2026) : les
  # écritures d'un exercice, journal par journal, avec un journal par compte de
  # banque et de caisse comme dans Winbooks. Lecture seule ; le découpage vit
  # dans `Accounting::JournalBook`. Écrans React
  # (`app/frontend/pages/finance/journals/`).
  class JournalsController < InertiaController
    include AccountingReactScreen
    open_to_entity_readers :index, :show

    PER_PAGE = 50

    before_action :set_scope

    def index
      journals = @book ? @book.journals : []

      render inertia: {
        guide: guide_props,
        **scope_props { |year| finance_journals_path(fiscal_year_id: year.id) },
        journals: journals.map do |journal|
          { key: journal.key, label: journal.label, count: journal.count, total_cents: journal.total_cents,
            last_label: long_date(journal.last_date), url: finance_journal_path(journal.key, fiscal_year_id: @year.id) }
        end,
        total_cents: journals.sum(&:total_cents),
        total_count: journals.sum(&:count),
        missing: missing_props
      }
    end

    def show
      journal = @book&.find(params[:id])
      return redirect_to(finance_journals_path(fiscal_year_id: @year&.id), alert: "Ce journal n'a pas d'écriture sur cet exercice.") if journal.nil?

      month = parsed_month
      scope = @book.entries(journal, month: month, query: params[:q])
      total = scope.count
      pages = [(total / PER_PAGE.to_f).ceil, 1].max
      page = params[:page].to_i.clamp(1, pages)
      entries = scope.offset((page - 1) * PER_PAGE).limit(PER_PAGE)
                     .includes(:fiscal_year, journal_lines: %i[general_account third_party])

      render inertia: {
        guide: guide_props,
        **scope_props { |year| finance_journal_path(journal.key, fiscal_year_id: year.id) },
        label: journal.label,
        months: month_segments(journal, month),
        query: params[:q].to_s,
        entries: entries.map { |entry| entry_props(entry) },
        total_count: total,
        total_cents: JournalLine.where(journal_entry_id: scope.unscope(:order).select(:id)).sum(:debit_cents),
        page: page,
        pages: pages,
        per_page: PER_PAGE,
        index_url: finance_journals_path(fiscal_year_id: @year.id)
      }
    end

    private

    # Un exercice appartient à une structure : il suffit à dire les deux. Sans
    # lui, l'exercice en cours de la fondation, sinon son dernier.
    def set_scope
      @entities = LegalEntity.actives.ordered.to_a
      @year = FiscalYear.find_by(id: params[:fiscal_year_id])
      @entity = @year&.legal_entity || @entities.find { |e| e.id == params[:legal_entity_id].to_i } ||
                @entities.find { |e| e.form == "foundation" } || @entities.first
      @year ||= default_year(@entity)
      @book = Accounting::JournalBook.new(@year) if @year
    end

    def default_year(entity)
      years = entity ? FiscalYear.where(legal_entity_id: entity.id).ordered.to_a : []
      years.find { |y| y.covers?(Date.current) } || years.first
    end

    # Les choix de structure et d'exercice. Changer de structure ramène à la
    # liste : elle n'a pas les mêmes comptes de banque.
    def scope_props
      years = @entity ? FiscalYear.where(legal_entity_id: @entity.id).ordered.to_a.reverse : []
      {
        entities: entity_reader? ? [] : @entities.map { |e| { label: e.name, href: finance_journals_path(legal_entity_id: e.id), current: e == @entity } },
        years: years.map { |y| { label: y.label, href: yield(y), current: y == @year } },
        entity_name: @entity&.name,
        year_label: @year&.label
      }
    end

    def month_segments(journal, month)
      url = ->(value) { finance_journal_path(journal.key, { fiscal_year_id: @year.id, mois: value, q: params[:q].presence }.compact) }
      [{ label: "Toute l'année", href: url.call(nil), current: month.nil?, count: journal.count }] +
        journal.counts_by_month.sort.map do |date, count|
          { label: I18n.l(date, format: "%B").capitalize, href: url.call(date.strftime("%Y-%m")), current: date == month, count: count }
        end
    end

    def missing_props
      return [] unless @book

      @book.missing_numbers.map do |journal, numbers|
        { label: JournalEntry::JOURNAL_LABELS.fetch(journal, journal), numbers: numbers.first(20), more: [numbers.size - 20, 0].max }
      end
    end

    def entry_props(entry)
      {
        id: entry.id,
        date_label: long_date(entry.entry_date),
        reference: entry.reference,
        label: entry.label,
        url: finance_journal_entry_path(entry),
        lines: entry.journal_lines.sort_by(&:id).map do |line|
          { id: line.id, account_code: line.general_account.code, account_name: line.general_account.name,
            third_party: line.third_party&.name, label: (line.label if line.label != entry.label),
            debit_cents: line.debit_cents, credit_cents: line.credit_cents }
        end
      }
    end

    def parsed_month
      params[:mois].present? ? Date.strptime(params[:mois].to_s, "%Y-%m") : nil
    rescue Date::Error
      nil
    end
  end
end
