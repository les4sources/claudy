module Bookkeeping
  # La file « À affecter » (Michael, 2026-09-30) et la revue des propositions :
  # chaque ligne avec ses pistes, sa suggestion et ce que son formulaire doit
  # savoir. `entries` : les lignes de la page, ou une seule après un geste.
  class QueueProps < BaseProps
    def initialize(entries, view:, comment_counts:, jev_enabled:, choices: AllocationChoices.new(view: view))
      super(view: view)
      @entries = entries
      @choices = choices
      @jev_enabled = jev_enabled
      @leads = QueueLeads.new(entries, view: view)
      @rows = CashEntryProps.new(view: view, comment_counts: comment_counts)
    end

    def list
      { days: CashEntryProps.days(@entries) { |entry| line(entry) }, choices: @choices.to_h, flows: choices(AccountEntry::FLOW_LABELS) }
    end

    def line(entry)
      waiting = entry.allocation_suggestions.select { |s| s.status == "pending" }.min_by { |s| [-s.confidence, s.id] }
      row = with_detail(entry)
      row.merge(
        hint: @leads.hint(entry), leads: @leads.for(entry),
        suggestion: waiting && suggestion(waiting),
        # Aucune règle ne couvre la ligne : Jev se demande à son ouverture,
        # pour ne jamais retenir l'écran.
        suggestion_url: (view.suggestion_finance_cash_entry_path(entry) if waiting.nil? && ask_jev?(entry)),
        # La liste des séjours pèse : elle ne se charge que pour la ligne ouverte.
        stays_url: (view.stays_finance_cash_entry_path(entry) if entry.incoming? && row[:remaining_cents].positive?),
        form: @choices.line(entry)
      )
    end

    def suggestion(suggestion)
      Bookkeeping::QueueProps.suggestion(suggestion, view: view, choices: @choices)
    end

    # Une proposition porte TOUJOURS son motif : on doit pouvoir juger sans
    # rouvrir la règle.
    def self.suggestion(suggestion, view:, choices: AllocationChoices.new(view: view))
      asks = choices.craft_allocation?(suggestion.cash_entry, suggestion.general_account_id)
      { id: suggestion.id, account: suggestion.general_account.to_s, team: suggestion.team&.name, amount_cents: suggestion.amount_cents,
        rationale: suggestion.rationale, source: suggestion.source_label, confidence: suggestion.confidence,
        # Vers le compte artisanat, accepter demande À QUI revient le virement.
        consignor_id: (choices.line(suggestion.cash_entry)[:consignor_id] if asks),
        url: view.finance_allocation_suggestion_path(suggestion) }
    end

    # La revue, par lot : une règle, ou un compte proposé par Jev.
    def review
      hints = @entries.to_h { |entry| [entry.id, @leads.hint(entry)] }.compact
      review = Finance::ProposalReview.new(@entries, pistes: hints)
      { size: @entries.size, proposals: review.proposals_count, lots: review.lots.map { |lot| lot(lot) },
        without: review.without_proposal.map { |entry| with_detail(entry).merge(why: why(entry, hints[entry.id])) },
        # Celles que Jev n'a pas encore vues : on peut les lui demander d'ici.
        askable: review.without_proposal.any? { |entry| entry.jev_checked_at.nil? && entry.cash_allocations.empty? },
        consignors: @choices.consignors.map { |consignor| { value: consignor.id.to_s, label: consignor.name } } }
    end

    private

    def with_detail(entry) = @rows.row(entry).merge(detail: @rows.detail(entry))
    def ask_jev?(entry) = @jev_enabled && entry.jev_checked_at.nil? && entry.cash_allocations.empty?

    def lot(lot)
      origin = if lot.rule then "→ #{lot.general_account}"
               elsif lot.jev? then "proposé par Jev"
               else "précédent du même IBAN"
               end
      { key: lot.key, title: lot.rule ? "Règle « #{lot.rule.label} »" : lot.general_account.to_s, origin: origin, total_cents: lot.total_cents,
        # Sa borne : une règle OU un compte de Jev. Sans borne, ligne par ligne.
        bounds: (bounds(lot) if lot.bulk?),
        rows: lot.rows.map { |row| with_detail(row.entry).merge(suggestion: suggestion(row.suggestion), hint: row.hint) } }
    end

    def bounds(lot)
      { allocation_rule_id: lot.rule&.id, jev_account_id: (lot.general_account.id unless lot.rule), confidence: lot.min_confidence }
    end

    def why(entry, hint)
      if hint then "Piste : #{hint}"
      elsif entry.cash_allocations.any? then "Déjà en partie affectée"
      elsif entry.jev_checked_at then "Jev n’est pas assez sûr"
      else "Pas encore demandée à Jev"
      end
    end
  end
end
