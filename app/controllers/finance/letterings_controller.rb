module Finance
  # Comptabilité › Livres › Lettrage (Michael, 2026-12-22, clôture 2026) : les
  # postes ouverts des comptes fournisseurs (44) et clients (40), tiers par
  # tiers. On y lettre une facture avec ce qui la paie, on y lettre d'un coup
  # les paires évidentes, et on y donne un tiers aux lignes qui n'en ont pas.
  # Écran React (`app/frontend/pages/finance/letterings/index.tsx`).
  class LetteringsController < InertiaController
    access_section :accounting

    before_action :set_accounting_shell
    before_action :set_scope

    NONE = "none".freeze
    PAGE_SIZE = 200

    def index
      render inertia: {
        guide: guide_props,
        entities: @entities.map { |e| { label: e.name, href: url(legal_entity_id: e.id, third_party_id: nil), current: e == @entity } },
        sides: Accounting::OpenItems::SIDES_FOR_SCREEN.map do |key, label|
          { label: label, href: url(side: key, third_party_id: nil), current: key == @items.side }
        end,
        side: @items.side,
        start_label: (long_date(@items.start_date) if @items.start_date),
        summaries: @items.summaries.map { |s| summary_props(s) },
        party: party_props,
        open_lines: party_scope(@items.open_lines).limit(PAGE_SIZE).map { |l| line_props(l) },
        open_total: party_scope(@items.open_lines).count,
        letterings: letterings_props,
        third_party_options: third_party_options,
        index_url: url(third_party_id: nil),
        create_url: finance_letterings_path,
        auto_url: auto_finance_letterings_path,
        assign_url: assign_finance_letterings_path,
        params: { legal_entity_id: @entity&.id, side: @items.side, third_party_id: params[:third_party_id].presence }
      }
    end

    def create
      lines = JournalLine.where(id: Array(params[:line_ids])).includes(:general_account, journal_entry: :legal_entity).to_a
      lettering = Accounting::LetterLines.new(lines: lines, user: current_user).run!
      redirect_back_or_to finance_letterings_path, notice: "Lettrage #{lettering.code} posé sur #{lines.size} lignes."
    rescue Accounting::LetterLines::Refused => e
      redirect_back_or_to finance_letterings_path, alert: e.message
    end

    def destroy
      lettering = Lettering.find(params[:id])
      Accounting::UnletterLines.new(lettering: lettering).run!
      redirect_back_or_to finance_letterings_path, notice: "Lettrage #{lettering.code} défait : ses lignes sont de nouveau ouvertes."
    end

    def auto
      ids = params[:third_party_id].present? ? [params[:third_party_id]] : @items.open_lines.where.not(third_party_id: nil).distinct.pluck(:third_party_id)
      count = Accounting::AutoLetter.new(open_items: @items, third_party_ids: ids, user: current_user).run!
      message = count.zero? ? "Aucune paire évidente à lettrer." : "#{count} lettrage#{'s' if count > 1} posé#{'s' if count > 1}."
      redirect_back_or_to finance_letterings_path, notice: message
    end

    def assign
      line = JournalLine.includes(:general_account, :journal_entry).find(params[:line_id])
      party = ThirdParty.find_by(id: params[:third_party_id])
      Accounting::AssignThirdParty.new(line: line, third_party: party, user: current_user).run!
      redirect_back_or_to finance_letterings_path, notice: "#{party.name} donné à la ligne du #{long_date(line.journal_entry.entry_date)}."
    rescue Accounting::AssignThirdParty::Refused => e
      redirect_back_or_to finance_letterings_path, alert: e.message
    end

    private

    def set_accounting_shell
      @accounting_view = true
      @page_guide_inline = true
    end

    def set_scope
      @entities = LegalEntity.actives.ordered.to_a
      @entity = @entities.find { |e| e.id == params[:legal_entity_id].to_i } || @entities.first
      @items = Accounting::OpenItems.new(legal_entity: @entity, side: params[:side].presence || "suppliers")
    end

    def url(**overrides)
      finance_letterings_path({ legal_entity_id: @entity&.id, side: @items.side, third_party_id: params[:third_party_id].presence }
                                .merge(overrides).compact)
    end

    def party_id = params[:third_party_id].presence

    def party_scope(scope)
      return JournalLine.none unless party_id

      scope = party_id == NONE ? scope.where(third_party_id: nil) : scope.where(third_party_id: party_id)
      scope.includes(:general_account, :third_party, journal_entry: :fiscal_year)
           .order("journal_entries.entry_date", "journal_lines.id")
    end

    def party_props
      return nil unless party_id

      party = ThirdParty.unscoped.find_by(id: party_id) unless party_id == NONE
      { id: party_id, name: party&.name || "(sans tiers)", none: party_id == NONE }
    end

    def summary_props(summary)
      id = summary.third_party&.id&.to_s || NONE
      { id: id, name: summary.name, count: summary.count, due_cents: summary.due_cents, none: summary.third_party.nil?,
        url: url(third_party_id: id) }
    end

    def line_props(line)
      entry = line.journal_entry
      { id: line.id, date_label: long_date(entry.entry_date), reference: entry.reference, label: line.label.presence || entry.label,
        account: line.general_account.code, signed_cents: line.signed_cents, locked: entry.locked?,
        hint: counterparty_hint(entry) }
    end

    # Pour donner un tiers : à qui la banque dit avoir payé.
    def counterparty_hint(entry)
      return nil unless entry.source_type == "CashEntry"

      cash_entry = CashEntry.find_by(id: entry.source_id)
      return nil unless cash_entry

      parts = [cash_entry.counterparty_name, cash_entry.communication].compact_blank
      parts.reject { |part| part.casecmp?(entry.label.to_s) }.join(" · ").presence
    end

    def letterings_props
      return [] unless party_id && party_id != NONE

      Lettering.where(legal_entity: @entity, third_party_id: party_id)
               .includes(:user, journal_lines: { journal_entry: :fiscal_year })
               .order(created_at: :desc).limit(100).map do |lettering|
        { id: lettering.id, code: lettering.code, author: lettering.user&.email, date_label: long_date(lettering.created_at.to_date),
          lines: lettering.journal_lines.sort_by { |l| l.journal_entry.entry_date }.map { |l| line_props(l) },
          destroy_url: finance_lettering_path(lettering) }
      end
    end

    def third_party_options
      return [] unless party_id == NONE

      scope = @items.side == "suppliers" ? ThirdParty.suppliers : ThirdParty.customers
      scope.actives.ordered.map { |t| { value: t.id.to_s, label: t.name } }
    end

    def guide_props
      page = Finance::Guide.page(controller_path, action_name)
      return nil unless page

      { purpose: page.purpose, steps: page.steps,
        terms: page.terms.map { |key| Finance::Guide.term(key) }.compact.map { |t| { word: t.word, definition: t.definition } } }
    end

    def long_date(date) = I18n.l(date, format: "%-d %B %Y")
  end
end
