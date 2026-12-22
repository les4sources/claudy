module Finance
  # Comptabilité › Livres › Opérations diverses (Michael, 2026-12-22) : ce que
  # le comptable passait à la main dans Winbooks, surtout à la clôture
  # (régularisations, extournes, reclassements des comptes d'attente,
  # provisions). Écran React (`app/frontend/pages/finance/manual_entries/`) ;
  # les règles vivent dans `Accounting::PostManualEntry`,
  # `Accounting::ExtourneManualEntry` et `Accounting::ReverseManualEntry`.
  #
  # Une OD passée ne se modifie pas : pas d'`edit`, pas de `destroy`. Elle
  # s'extourne au 1er jour de l'exercice suivant ou se contre-passe.
  class ManualEntriesController < InertiaController
    access_section :accounting

    before_action :set_accounting_shell
    before_action :set_manual_entry, only: %i[show extourne reverse]

    REGULARISATION_PREFIXES = %w[490 491 492 493].freeze

    def index
      entities = LegalEntity.actives.ordered.to_a
      entity = entities.find { |e| e.id == params[:legal_entity_id].to_i }
      scope = ManualEntry.ordered.includes(:legal_entity, :user, journal_entry: [:fiscal_year, :journal_lines, :reversal])
      scope = scope.where(legal_entity: entity) if entity
      extourned = ManualEntry.where.not(extourne_of_id: nil).pluck(:extourne_of_id).to_set

      render inertia: {
        guide: guide_props,
        entities: [{ label: "Toutes", href: finance_manual_entries_path, current: entity.nil? }] +
                  entities.map { |e| { label: e.name, href: finance_manual_entries_path(legal_entity_id: e.id), current: e == entity } },
        entries: scope.limit(500).map { |m| row_props(m, extourned) },
        new_url: new_finance_manual_entry_path(legal_entity_id: entity&.id)
      }
    end

    def new
      entities = LegalEntity.actives.ordered.to_a
      entity = entities.find { |e| e.id == params[:legal_entity_id].to_i } || entities.first
      date = parsed_date(params[:date]) || Date.current
      regularisations = entity && regularisation_lines(entity, date)
      prefill = params[:prefill] == "regularisations" && regularisations.present?

      render inertia: {
        guide: guide_props,
        options: form_options(entities),
        closed_months: MonthClosing.pluck(:period_month).map { |d| d.strftime("%Y-%m") },
        defaults: {
          legal_entity_id: entity&.id&.to_s,
          entry_date: (prefill ? regularisations.first[:date] : date).iso8601,
          label: (prefill ? "Extourne des régularisations de l'exercice précédent" : ""),
          reason: "",
          lines: prefill ? regularisations.map { |line| line.except(:date) } + [blank_line] : [blank_line, blank_line]
        },
        prefilled: prefill,
        regularisations_url: (if regularisations.present? && !prefill
                                new_finance_manual_entry_path(legal_entity_id: entity.id, prefill: "regularisations", date: date)
                              end),
        create_url: finance_manual_entries_path,
        index_url: finance_manual_entries_path
      }
    end

    def create
      attrs = params.fetch(:manual_entry, {})
      entity = LegalEntity.find_by(id: attrs[:legal_entity_id])
      entry = Accounting::PostManualEntry.new(
        legal_entity: entity, entry_date: parsed_date(attrs[:entry_date]), label: attrs[:label], reason: attrs[:reason],
        lines: lines_param(attrs), user: current_user, piece: attrs[:piece].presence
      ).run!
      redirect_to finance_manual_entry_path(entry), notice: "#{entry.reference} passée au grand livre."
    rescue Accounting::PostManualEntry::Refused => e
      redirect_back_or_to new_finance_manual_entry_path, inertia: { errors: prefixed(e.errors) }
    end

    def show
      journal_entry = @manual_entry.journal_entry
      extourne = @manual_entry.extourne
      reversal = @manual_entry.reversal
      extourne_service = Accounting::ExtourneManualEntry.new(manual_entry: @manual_entry)
      extourne_year = journal_entry && @manual_entry.legal_entity.fiscal_year_for(extourne_service.date)

      render inertia: {
        guide: guide_props,
        entry: {
          id: @manual_entry.id,
          reference: @manual_entry.reference,
          label: @manual_entry.label,
          reason: @manual_entry.reason,
          entity: @manual_entry.legal_entity.name,
          date_label: long_date(@manual_entry.entry_date),
          entry_date: @manual_entry.entry_date.iso8601,
          author: @manual_entry.user&.display_name,
          posted_label: (I18n.l(journal_entry.posted_at, format: "%-d %B %Y à %Hh%M") if journal_entry),
          locked: journal_entry&.locked? || false,
          fiscal_year: journal_entry&.fiscal_year&.label,
          piece: (piece_props if @manual_entry.piece.attached?),
          total_cents: @manual_entry.total_cents,
          lines: journal_entry ? journal_entry.journal_lines.includes(:general_account, :third_party, :team).order(:id).map { |l| line_props(l) } : [],
          extourne_of: link_props(@manual_entry.extourne_of),
          extourne: (extourne && { reference: extourne.reference, url: finance_manual_entry_path(extourne) }),
          reversal: (reversal && { reference: reversal.reference, date_label: long_date(reversal.entry_date), by: reversal.whodunnit })
        },
        can_extourne: journal_entry.present? && !@manual_entry.extourne? && extourne.nil? && reversal.nil?,
        extourne_date_label: long_date(extourne_service.date),
        extourne_year_missing: extourne_year.blank? || extourne_year.closed?,
        can_reverse: journal_entry.present? && reversal.nil? && (extourne.nil? || extourne.reversed?),
        reverse_default_date: [Date.current, @manual_entry.entry_date].max.iso8601,
        urls: {
          index: finance_manual_entries_path,
          extourne: extourne_finance_manual_entry_path(@manual_entry),
          reverse: reverse_finance_manual_entry_path(@manual_entry),
          fiscal_years: finance_fiscal_years_path
        }
      }
    end

    def extourne
      extourne = Accounting::ExtourneManualEntry.new(manual_entry: @manual_entry, user: current_user).run!
      redirect_to finance_manual_entry_path(extourne), notice: "Extourne passée : #{extourne.reference}, le #{long_date(extourne.entry_date)}."
    rescue Accounting::PostManualEntry::Refused => e
      redirect_to finance_manual_entry_path(@manual_entry), alert: e.errors.values.join(" ")
    end

    def reverse
      attrs = params.fetch(:reversal, {})
      mirror = Accounting::ReverseManualEntry.new(
        manual_entry: @manual_entry, entry_date: parsed_date(attrs[:entry_date]), reason: attrs[:reason], user: current_user
      ).run!
      redirect_to finance_manual_entry_path(@manual_entry), notice: "Opération contre-passée : #{mirror.reference}."
    rescue Accounting::PostManualEntry::Refused => e
      redirect_to finance_manual_entry_path(@manual_entry), inertia: { errors: prefixed(e.errors, "reversal") }
    end

    private

    # La coquille de la Comptabilité (barre des files) et l'aide de l'écran,
    # que la page React rend elle-même sous son en-tête.
    def set_accounting_shell
      @accounting_view = true
      @page_guide_inline = true
    end

    def set_manual_entry
      @manual_entry = ManualEntry.includes(:legal_entity, journal_entry: :fiscal_year).find(params[:id])
    end

    def guide_props
      page = Finance::Guide.page(controller_path, action_name)
      return nil unless page

      { purpose: page.purpose, steps: page.steps,
        terms: page.terms.map { |key| Finance::Guide.term(key) }.compact.map { |t| { word: t.word, definition: t.definition } } }
    end

    def form_options(entities)
      treasury = Accounting::PostManualEntry.treasury_account_ids
      {
        entities: select_options(entities, label: :name),
        accounts: select_options(GeneralAccount.actives.ordered.where.not(id: treasury).reject(&:appropriation?)),
        third_parties: select_options(ThirdParty.actives.ordered, label: :name),
        teams: select_options(Team.ordered, label: :name)
      }
    end

    def blank_line = { account_id: "", debit_cents: nil, credit_cents: nil, third_party_id: "", team_id: "", label: "" }

    # Les comptes de régularisation (490 à 493) de l'à-nouveau de l'exercice
    # qui couvre `date`, en miroir : la première moitié de leur extourne. La
    # contrepartie (le produit, la charge d'origine) n'est pas dans l'à-nouveau :
    # c'est à la personne de la donner.
    def regularisation_lines(entity, date)
      year = entity.fiscal_year_for(date)
      return [] if year.blank? || year.closed?

      lines = JournalLine.joins(:general_account)
                         .where(journal_entry_id: Accounting::Balances.opening_entries(year).select(:id))
                         .where("general_accounts.code LIKE ANY (ARRAY[?])", REGULARISATION_PREFIXES.map { |p| "#{p}%" })
      lines.group(:general_account_id, :third_party_id).sum("journal_lines.debit_cents - journal_lines.credit_cents").filter_map do |(account_id, third_party_id), sum|
        cents = sum.to_i
        next if cents.zero?

        { date: year.starts_on, account_id: account_id.to_s, third_party_id: third_party_id.to_s, team_id: "",
          debit_cents: (cents.negative? ? -cents : nil), credit_cents: (cents.positive? ? cents : nil),
          label: "Extourne de l'à-nouveau" }
      end
    end

    def lines_param(attrs)
      raw = attrs[:lines]
      raw = raw.values if raw.respond_to?(:values) && !raw.is_a?(Array)
      Array(raw).map do |line|
        line = line.respond_to?(:permit) ? line.permit(:account_id, :debit_cents, :credit_cents, :third_party_id, :team_id, :label) : line
        line.to_h.symbolize_keys
      end
    end

    def prefixed(errors, scope = "manual_entry")
      errors.transform_keys { |key| "#{scope}.#{key}" }
    end

    def row_props(entry, extourned)
      journal_entry = entry.journal_entry
      state = if journal_entry&.reversal then { kind: "off", label: "Contre-passée" }
              elsif journal_entry && extourned.include?(journal_entry.id) then { kind: "ok", label: "Extournée" }
              elsif entry.extourne? then { kind: "pre", label: "Extourne" }
              end
      {
        id: entry.id,
        date_label: long_date(entry.entry_date),
        reference: entry.reference,
        label: entry.label,
        entity: entry.legal_entity.name,
        author: entry.user&.display_name,
        total_cents: journal_entry ? journal_entry.journal_lines.sum(&:debit_cents) : 0,
        state: state,
        url: finance_manual_entry_path(entry)
      }
    end

    def line_props(line)
      {
        id: line.id,
        account_code: line.general_account.code,
        account_name: line.general_account.name,
        third_party: line.third_party&.name,
        team: line.team&.name,
        label: line.label,
        debit_cents: line.debit_cents,
        credit_cents: line.credit_cents,
        ledger_url: finance_ledger_path(general_account_id: line.general_account_id, legal_entity_id: @manual_entry.legal_entity_id,
                                        from: line.journal_entry.fiscal_year.starts_on, to: line.journal_entry.fiscal_year.ends_on)
      }
    end

    def link_props(journal_entry)
      return nil if journal_entry.blank?

      source = journal_entry.source
      { reference: journal_entry.reference, url: (finance_manual_entry_path(source) if source.is_a?(ManualEntry)) }
    end

    def piece_props
      { name: @manual_entry.piece.filename.to_s, url: rails_blob_path(@manual_entry.piece, disposition: "inline") }
    end

    def long_date(date) = I18n.l(date, format: "%-d %B %Y")

    def parsed_date(raw)
      raw.present? ? Date.parse(raw.to_s) : nil
    rescue Date::Error
      nil
    end
  end
end
