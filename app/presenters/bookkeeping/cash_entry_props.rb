module Bookkeeping
  # Une ligne de trésorerie telle que la montrent le journal, la file « À
  # affecter », la revue des propositions et sa propre fiche : ce qu'on lit en
  # premier (la communication), d'où vient l'argent, combien, ce qui reste.
  class CashEntryProps < BaseProps
    STATUS_KINDS = { "pending" => "todo", "allocated" => "ok", "excluded" => "off" }.freeze

    # `comment_counts` : { cash_entry_id => nombre }, compté une fois par page.
    def initialize(view:, comment_counts: {})
      super(view: view)
      @comment_counts = comment_counts
    end

    def row(entry)
      count = @comment_counts[entry.id].to_i
      {
        id: entry.id,
        date: field(entry.entry_date),
        long_date: long_date(entry.entry_date),
        title: view.libelle_principal(entry).presence,
        party: entry.counterparty_name.presence || entry.cash_account.name,
        source: source(entry.cash_account),
        amount_cents: entry.amount_cents,
        # Déjà affectée en partie : ce qu'il reste, sinon rien à préciser.
        remaining_cents: remaining(entry),
        started: allocated(entry) != 0,
        status: { kind: STATUS_KINDS.fetch(entry.status), label: entry.status_label },
        comments: ({ count: count, url: view.finance_cash_entry_path(entry, anchor: Comment.thread_dom_id(entry)) } if count.positive?),
        url: view.entity_open_path(view.finance_cash_entry_path(entry))
      }
    end

    # Tout ce que la banque dit de la ligne, pour la fenêtre de détail.
    def detail(entry)
      heading = entry.counterparty_name.presence || entry.label
      other_label = entry.label if entry.label != heading && entry.label != entry.communication
      { heading: heading, account: entry.cash_account.name, counterparty: entry.counterparty_name.presence,
        iban: entry.counterparty_iban.presence, value_date: long_date(entry.value_date), transaction_code: entry.transaction_code.presence,
        statement_ref: entry.statement_ref.presence, communication: entry.communication.presence, label: other_label.presence,
        allocations: entry.cash_allocations.sort_by(&:id).map { |allocation| allocation(allocation) } }
    end

    def allocation(allocation)
      { id: allocation.id, account: allocation.general_account.to_s, team: allocation.team&.name, entity: allocation.legal_entity.name,
        amount_cents: allocation.amount_cents }
    end

    # Les lignes d'une page, une journée par groupe : la date se lit une fois.
    def self.days(entries)
      entries.group_by(&:entry_date).map do |date, lines|
        { date: date.iso8601, day: date.day, month: I18n.l(date, format: "%B"), weekday: I18n.l(date, format: "%A"),
          # Deux années dans la même liste ne se confondent pas (Michael, 2026-11-26).
          year: (date.year if date.year != Date.current.year), title: I18n.l(date, format: "%A %-d %B %Y"),
          lines: lines.map { |entry| yield entry } }
      end
    end

    private

    # Le logo n'est posé que sur le compte Triodos lui-même : c'est la
    # fondation qu'il désigne, pas « une banque » en général.
    def source(account)
      { kind: account.kind, triodos: account.name.to_s.match?(/triodos/i),
        title: "#{account.name} (#{account.kind_label})" }
    end

    # Sur les parts chargées avec la page, pas en une somme SQL par ligne.
    def allocated(entry) = entry.cash_allocations.sum(&:amount_cents)
    def remaining(entry) = entry.amount_cents - allocated(entry)
  end
end
