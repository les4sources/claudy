module Bookkeeping
  # Les virements internes sans retour (`Accounting::InternalTransfers`), dits
  # pour quelqu'un qui doit aller chercher l'argent : d'où il est parti, qui
  # l'avait, et où l'autre moitié se cache peut-être.
  class InternalTransferProps < BaseProps
    # Les virements soldés sont là pour vérifier, pas pour tout relire.
    MATCHED_SHOWN = 100

    HOW = {
      "lettering" => "Pointé à la main", "reversal" => "Écriture contre-passée", "payout" => "Même versement Stripe",
      "pair" => "Même montant, dates proches", "far" => "Seul montant pareil",
      "several" => "En plusieurs fois", "partial" => "Rendu en partie"
    }.freeze

    OUT = {
      "cash" => "Sorti de la caisse, pas revenu", "bank" => "Parti de la banque, pas arrivé ailleurs",
      "stripe" => "Versé par Stripe, pas retrouvé en banque"
    }.freeze
    IN = {
      "cash" => "Entré en caisse, départ pas trouvé", "bank" => "Reçu en banque, départ pas trouvé",
      "stripe" => "Arrivé chez Stripe, départ pas trouvé"
    }.freeze

    def index(transfers)
      cash, others = transfers.current_groups.partition(&:cash_exit?)
      # Par personne, les lignes sans nom à la fin.
      cash = cash.sort_by { |group| [group.person ? 0 : 1, group.person&.name.to_s, group.date] }
      out, back = others.partition(&:out?)
      {
        codes: transfers.accounts.map(&:code),
        balance: { cents: transfers.balance_cents, detail: balance_detail(transfers) },
        totals: { cash: total("Sorti de la caisse, pas revenu", cash), out: total("Autres départs sans arrivée", out),
                  in: total("Arrivées sans départ", back), carried: total("Reporté de l'année d'avant", transfers.carried_groups) },
        cash_rows: cash.map { |group| row(group) },
        other_rows: others.map { |group| row(group) },
        carried_rows: transfers.carried_groups.map { |group| row(group) },
        matched: transfers.matched_groups.first(MATCHED_SHOWN).map { |group| matched(group) },
        matched_count: transfers.matched_groups.size
      }
    end

    private

    def balance_detail(transfers)
      return if transfers.accounts.empty?

      detail("ecritures", comptes: transfers.accounts.map(&:id), structures: transfers.legal_entity.id, colonne: "solde",
                          du: (transfers.fiscal_year&.starts_on || transfers.date.beginning_of_year).iso8601, au: transfers.date.iso8601)
    end

    def total(title, groups)
      { cents: groups.sum(&:cents), count: groups.size,
        detail: parts(title, groups.map { |group| part(title_of(group), group.cents, date_label: long_date(group.date), detail: group_detail(group)) }) }
    end

    def row(group)
      main = group.main
      {
        id: main.line.id, line_ids: group.moves.map { |move| move.line.id }, title: title_of(group), date_label: long_date(group.date),
        place: main.cash_account&.name || main.entry.journal_label, state: state(group), who: group.person&.name,
        url: move_url(main), cents: group.cents, detail: group_detail(group),
        how: (HOW.fetch(group.how) if group.how), others: (group.moves - [main]).map { |move| move_props(move) }, initial_cents: main.cents,
        lettering: lettering(group),
        previous_url: (view.finance_internal_transfers_path(legal_entity_id: main.entry.legal_entity_id, date: group.date - 1) if main.opening?),
        leads: group.leads.map { |entry| lead(entry) }
      }
    end

    def matched(group)
      { id: group.moves.first.line.id, how: HOW.fetch(group.how), cents: group.moves.map(&:cents).select(&:positive?).sum,
        moves: group.moves.sort_by { |move| [move.date, move.line.id] }.map { |move| move_props(move) }, lettering: lettering(group) }
    end

    def lettering(group)
      group.lettering && { code: group.lettering.code, destroy_url: view.finance_lettering_path(group.lettering) }
    end

    def move_props(move)
      { id: move.line.id, label: move.label, date_label: long_date(move.date), place: move.cash_account&.name || move.entry.journal_label,
        cents: move.cents, url: move_url(move) }
    end

    def group_detail(group)
      parts(title_of(group), group.moves.map { |move| part(move.label, move.cents, date_label: long_date(move.date), entry_id: move.entry.id, sub: move.entry.reference) })
    end

    def title_of(group) = group.main.opening? ? "À-nouveau #{group.main.entry.fiscal_year.label}" : group.main.label

    def state(group)
      return "Solde repris de l'année d'avant, sans détail" if group.main.opening?

      (group.out? ? OUT : IN).fetch(group.main.kind, group.out? ? "Écriture au débit, sans contrepartie" : "Écriture au crédit, sans contrepartie")
    end

    def move_url(move)
      return view.finance_cash_entry_path(move.cash_entry) if move.cash_entry
      return view.finance_manual_entry_path(move.entry.source_id) if move.entry.source_type == "ManualEntry"

      view.finance_journal_entry_path(move.entry)
    end

    def lead(entry)
      codes = entry.cash_allocations.map { |allocation| allocation.general_account.code }.uniq
      { id: entry.id, label: entry.counterparty_name.presence || entry.label, date_label: long_date(entry.entry_date),
        place: entry.cash_account.name, url: view.finance_cash_entry_path(entry),
        state: codes.empty? ? "à affecter" : "affectée au #{codes.to_sentence}" }
    end
  end
end
