module Bookkeeping
  # La revue de l'année (`Accounting::YearReview`) : l'avancement, les comptes à
  # relire, ce qui reste à affecter ; et les lignes d'un compte quand il s'ouvre.
  class YearReviewProps < BaseProps
    FAMILY_LABELS = { "charges" => "Charges", "produits" => "Produits", "bilan" => "Bilan" }.freeze

    def initialize(review, view:, params:)
      super(view: view)
      @review = review
      @year = review.year
      @family = params[:famille].presence_in(Accounting::YearReview::FAMILIES.keys)
      @to_read = params[:etat] == "a-relire"
    end

    def to_h
      {
        year: { id: @year.id, label: @year.label, entity: @year.legal_entity.name, closed: @year.closed? },
        query: @review.query.to_s,
        progress: { done: in_family.count(&:done?), total: in_family.size },
        families: segments(:famille, @family, nil => "Tous les comptes", **FAMILY_LABELS),
        states: segments(:etat, @to_read ? "a-relire" : nil, nil => "Tout", "a-relire" => "À relire"),
        accounts: shown.map { |row| row_props(row) },
        pending: pending,
        # Sorties du circuit avec un motif : ni affectées ni à affecter.
        excluded: { count: @review.excluded_count, url: view.finance_cash_entries_path(status: "excluded", from: @year.starts_on, to: @year.ends_on) },
        clear_url: url(q: nil)
      }
    end

    def account(account)
      lines = @review.lines_of(account)
      pieces = preload_pieces(lines)
      cancelled = @review.cancelled_count(account)
      {
        lines: lines.map { |line| line_props(line, pieces, yield(line.journal_entry)) },
        cancelled: ({ count: cancelled, url: ledger_url(account) } if cancelled.positive?)
      }
    end

    private

    def in_family
      @in_family ||= @family ? @review.rows.select { |row| Accounting::YearReview::FAMILIES.fetch(@family).include?(row.account.klass) } : @review.rows
    end

    def shown = @to_read ? in_family.reject(&:done?) : in_family

    def row_props(row)
      review = row.review
      { id: row.account.id, code: row.account.code, label: row.account.to_s, count: row.count, closing_cents: row.closing_cents,
        detail: "#{detail("ecritures", comptes: row.account.id, structures: @year.legal_entity_id, du: @year.starts_on.iso8601, au: @year.ends_on.iso8601)}&colonne=solde",
        # Changent dès qu'une ligne arrive ou part : l'écran relit alors le compte.
        stamp: Digest::MD5.hexdigest(row.line_ids.sort.join(",")).first(8),
        url: view.finance_year_review_account_path(row.account, { fiscal_year_id: @year.id, q: @review.query }.compact),
        done: row.done?, fresh_ids: row.fresh_ids,
        reviewed: ([long_date(review.updated_at.to_date), review.user&.email].compact.join(", par ") if review) }
    end

    # Chaque ligne en attente prend un seul compte ici ; répartir ou rapprocher
    # d'une pièce se fait sur sa fiche.
    def pending
      choices = nil
      @review.pending.map do |entry|
        choices ||= AllocationChoices.new(view: view)
        form = choices.line(entry)
        { id: entry.id, date_label: long_date(entry.entry_date), title: view.libelle_principal(entry).presence || entry.label,
          party: entry.counterparty_name.presence, account: entry.cash_account.name,
          remaining_cents: entry.amount_cents - entry.cash_allocations.sum(&:amount_cents), url: view.finance_cash_entry_path(entry),
          form: form }
      end
    end

    def line_props(line, pieces, url)
      entry = line.journal_entry
      piece = pieces[[entry.source_type, entry.source_id]]
      label = line.label.presence || entry.label
      party = line.third_party&.name || party_of(piece)
      { id: line.id, entry_id: entry.id, date: entry.entry_date.iso8601, date_label: long_date(entry.entry_date), reference: entry.reference,
        url: url, label: label, note: note_of(piece, label), third_party: party, team: line.team&.name,
        debit_cents: line.debit_cents, credit_cents: line.credit_cents,
        change_url: (view.finance_journal_line_path(line) unless entry.locked?) }
    end

    # Le libellé ne dit pas toujours qui a payé quoi : la pièce, si.
    def preload_pieces(lines)
      wanted = lines.map(&:journal_entry).group_by(&:source_type)
      { CashEntry => [], PurchaseInvoice => :third_party }.flat_map do |model, with|
        model.includes(with).where(id: wanted.fetch(model.name, []).map(&:source_id)).map { |piece| [[model.name, piece.id], piece] }
      end.to_h
    end

    def party_of(piece)
      case piece
      when CashEntry then piece.counterparty_name.presence
      when PurchaseInvoice then piece.third_party&.name
      end
    end

    # La communication du virement, quand elle ajoute quelque chose au libellé.
    def note_of(piece, label)
      return unless piece.is_a?(CashEntry)

      text = view.libelle_principal(piece).presence || piece.label
      text unless text.blank? || label.include?(text)
    end

    def ledger_url(account)
      view.finance_ledger_path(general_account_id: account.id, legal_entity_id: @year.legal_entity_id, from: @year.starts_on, to: @year.ends_on)
    end

    def segments(param, current, **choices)
      choices.map { |value, label| { label: label, href: url(param => value), current: value == current } }
    end

    def url(**changes)
      kept = { fiscal_year_id: @year.id, q: @review.query, famille: @family, etat: ("a-relire" if @to_read) }
      view.finance_year_review_path(kept.merge(changes).compact)
    end
  end
end
