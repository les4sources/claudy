module Accounting
  # Les virements internes d'une structure à une date (demande de Gaëlle,
  # 2026-12-29) : le 580000 est un compte de passage, l'argent y entre d'un
  # côté et en ressort de l'autre. S'il n'est pas à zéro, quelque chose n'est pas
  # arrivé ; ce service dit QUOI, et chez qui, au lieu du seul solde.
  #
  # Une ligne au débit est de l'argent PARTI d'un compte (la caisse, la banque,
  # Stripe) ; au crédit, de l'argent ARRIVÉ sur un compte. On les met en face,
  # du plus sûr au moins sûr :
  #
  #   1. ce qu'une personne a pointé ensemble (`Lettering`) : jamais remis en
  #      cause ;
  #   2. une écriture et sa contre-passation ;
  #   3. les deux moitiés d'un même versement Stripe ;
  #   4. un départ et une arrivée du même montant, à des dates proches, ou plus
  #      loin pour un gros montant qui n'a qu'un seul vis-à-vis ;
  #   5. un départ rendu en plusieurs fois, ou plusieurs rendus d'un coup, quand
  #      UNE seule combinaison fait le compte ;
  #   6. un retour partiel de la même personne : le reste demeure ouvert.
  #
  # L'à-nouveau est un montant sans détail. Quand ce qui restait ouvert à la fin
  # de l'exercice précédent fait exactement ce montant, on le remplace par ces
  # lignes : un emprunt de décembre rendu en janvier se retrouve.
  #
  # La somme de ce qui reste ouvert EST le solde du compte. Lecture seule.
  class InternalTransfers
    PREFIX = "58".freeze
    # Combien de jours séparent au plus un départ et son arrivée, dans un sens ou
    # dans l'autre : la caisse se note parfois après coup, l'ancien logiciel
    # datait en fin de mois.
    WINDOW = 60
    # Un gros montant seul de son espèce se retrouve plus loin.
    LARGE_CENTS = 500_00
    LARGE_WINDOW = 180
    # Au-delà, essayer toutes les combinaisons ne prouverait plus rien.
    MAX_CANDIDATES = 14
    MAX_PARTS = 4
    MAX_LEADS = 3

    Move = Struct.new(:line, :cash_entry, :person, :payout_id, keyword_init: true) do
      def entry = line.journal_entry
      def cents = line.signed_cents
      def date = entry.entry_date
      def label = line.label.presence || entry.label
      def cash_account = cash_entry&.cash_account
      def kind = cash_account&.kind
      def opening? = entry.journal == "opening"
    end

    # Des lignes qui se répondent, et ce qu'il en reste (zéro quand c'est soldé).
    # `how` : ce qui les a mises ensemble, `nil` pour une ligne seule.
    Group = Struct.new(:moves, :how, :lettering, :leads, keyword_init: true) do
      def cents = moves.sum(&:cents)
      def open? = !cents.zero?
      def out? = cents.positive?
      # La ligne qui porte ce qui reste : le départ d'un emprunt rendu à moitié.
      def main = moves.select { |move| move.cents.positive? == out? }.max_by { |move| move.cents.abs }
      def person = moves.filter_map(&:person).first
      def date = main.date
      def dates = moves.map(&:date)
      def opening? = moves.any?(&:opening?)
      def cash_exit? = out? && main.kind == "cash"
      def absorb(other, how) = self.class.new(moves: moves + other.moves, how: how, lettering: lettering || other.lettering)
    end

    attr_reader :legal_entity, :date

    def initialize(legal_entity:, date:)
      @legal_entity = legal_entity
      @date = date
    end

    def fiscal_year = legal_entity.fiscal_year_for(date)
    def accounts = @accounts ||= GeneralAccount.where("code LIKE ?", "#{PREFIX}%").order(:code).to_a
    # Avec un à-nouveau, le compte repart de lui (`Accounting::Balances`).
    def start_date = @start_date ||= (fiscal_year.starts_on if Balances.opening?(fiscal_year))

    def balance_cents = groups.sum(&:cents)
    def open_groups = @open_groups ||= with_leads(groups.select(&:open?).sort_by { |group| [group.date, group.main.line.id] })
    def matched_groups = groups.reject(&:open?).sort_by { |group| [group.dates.max, group.moves.first.line.id] }.reverse

    # Ce qui est sorti d'une caisse et n'est pas revenu : ce qu'on demande aux
    # gens de rendre. Le reste concerne la banque, Stripe ou les écritures.
    def cash_exits = current_groups.select(&:cash_exit?)

    # Ce que l'exercice a reçu de l'année d'avant et n'a pas touché : à part,
    # pour ne pas noyer ce qui date de cette année.
    def carried_groups = open_groups.select { |group| carried?(group) }
    def current_groups = open_groups.reject { |group| carried?(group) }

    def groups
      @groups ||= begin
        @pool = carried + moves(own_lines).map { |move| Group.new(moves: [move]) }
        merge_by("lettering") { |group| group.moves.filter_map { |move| move.line.lettering_id }.first }
        @pool.each { |group| group.lettering = group.moves.filter_map { |move| move.line.lettering }.first }
        merge_reversals
        merge_payouts
        merge_pairs
        merge_large_pairs
        merge_combinations
        merge_partials
        @pool
      end
    end

    private

    def carried?(group) = group.opening? || (start_date.present? && group.dates.max < start_date)

    # --- Les lignes ------------------------------------------------------------

    def scope
      lines = JournalLine.joins(:journal_entry)
                         .where(general_account_id: accounts.map(&:id), journal_entries: { legal_entity_id: legal_entity.id })
                         .where("journal_entries.entry_date <= ?", date)
      start_date ? lines.where("journal_entries.entry_date >= ?", start_date) : lines
    end

    def own_lines
      previous ? scope.where.not(id: opening_lines.select(:id)) : scope
    end

    def opening_lines = scope.where(journal_entry_id: Balances.opening_entries(fiscal_year).select(:id))

    # L'exercice d'avant, quand ce qu'il laissait ouvert explique l'à-nouveau.
    def previous
      return @previous if defined?(@previous)

      @previous = nil
      return unless start_date && opening_lines.where.not(lettering_id: nil).none?

      before = self.class.new(legal_entity: legal_entity, date: start_date - 1)
      opening = opening_lines.to_a.sum(&:signed_cents)
      @previous = before if !opening.zero? && before.fiscal_year && before.balance_cents == opening
    end

    # Repris un par un : un groupe à moitié soldé garde ses deux moitiés.
    def carried = previous ? previous.groups.select(&:open?) : []

    def moves(lines)
      lines = lines.includes(:lettering, journal_entry: :fiscal_year).order("journal_entries.entry_date", "journal_lines.id").to_a
      ids = lines.filter_map { |line| line.journal_entry.source_id if line.journal_entry.source_type == "CashEntry" }
      entries = CashEntry.where(id: ids).includes(:cash_account).index_by(&:id)
      payouts = CashAllocation.where(cash_entry_id: ids, document_type: "StripePayout").pluck(:cash_entry_id, :document_id).to_h
      lines.map do |line|
        entry = entries[line.journal_entry.source_id] if line.journal_entry.source_type == "CashEntry"
        Move.new(line: line, cash_entry: entry, payout_id: payouts[entry&.id], person: person_for(line, entry))
      end
    end

    # Une personne nommée par la ligne : son IBAN d'abord, sinon son prénom dans
    # le libellé (« Cash Béné »). Deux personnes possibles : aucune.
    def person_for(line, entry)
      iban = compact(entry&.counterparty_iban)
      owners = iban.present? ? people.select { |person| compact(person.iban) == iban } : []
      return owners.first if owners.one?

      text = [line.label, line.journal_entry.label, entry&.label, entry&.communication, entry&.counterparty_name].compact.join(" ")
      words = plain(text).scan(/[a-z]{4,}/).uniq
      named = people.select { |person| words.any? { |word| same_name?(word, first_names[person.id]) } }
      named.first if named.one?
    end

    def people = @people ||= Human.including_inactive.to_a
    def first_names = @first_names ||= people.to_h { |person| [person.id, plain(person.name)[/[a-z]{4,}/]] }
    # « bene » et « benedicte » ; pas « mari » et « marianne » dans l'autre sens
    # d'un mot de trois lettres : quatre au moins.
    def same_name?(word, name) = name.present? && (name.start_with?(word) || word.start_with?(name))
    def plain(text) = I18n.transliterate(text.to_s).downcase
    def compact(iban) = iban.to_s.gsub(/[^A-Za-z0-9]/, "").upcase

    # --- Mettre en face --------------------------------------------------------

    # Ce qu'on peut encore rapprocher tout seul : ni pointé à la main, ni
    # l'à-nouveau en bloc, ni déjà soldé.
    def free = @pool.select { |group| group.open? && group.lettering.nil? && !group.opening? }

    def merge(groups, how)
      first, *others = groups
      merged = others.reduce(first) { |group, other| group.absorb(other, how) }
      merged.how = how
      @pool = @pool.reject { |group| groups.any? { |other| other.equal?(group) } } << merged
      merged
    end

    def merge_by(how, from: @pool, &key)
      from.group_by(&key).each { |value, groups| merge(groups, how) if value && groups.size > 1 }
    end

    def merge_reversals
      single = @pool.select { |group| group.lettering.nil? }
      by_entry = single.group_by { |group| group.moves.first.entry.id }
      single.each do |group|
        origin = by_entry[group.moves.first.entry.reversal_of_id] or next
        pair = origin + by_entry[group.moves.first.entry.id]
        next unless pair.sum(&:cents).zero? && pair.all? { |member| @pool.any? { |kept| kept.equal?(member) } }

        merge(pair, "reversal")
      end
    end

    def merge_payouts
      free.group_by { |group| group.moves.first.payout_id }.each do |payout, groups|
        merge(groups, "payout") if payout && groups.map(&:out?).uniq.size > 1
      end
    end

    # Les paires du même montant, la plus plausible d'abord : dates proches, et
    # la même personne des deux côtés quand le libellé la nomme.
    def merge_pairs
      arrivals = free.reject(&:out?).group_by { |group| -group.cents }
      pairs = free.select(&:out?).flat_map do |departure|
        arrivals.fetch(departure.cents, []).select { |arrival| close?(departure, arrival) }
                .map { |arrival| [distance(departure, arrival), departure, arrival] }
      end
      used = Set.new.compare_by_identity
      pairs.sort_by { |score, departure, arrival| [score, departure.date, departure.main.line.id, arrival.main.line.id] }.each do |_, departure, arrival|
        next if used.include?(departure) || used.include?(arrival)

        used << departure << arrival
        merge([departure, arrival], "pair")
      end
    end

    def merge_large_pairs
      free.group_by { |group| group.cents.abs }.each do |cents, groups|
        next if cents < LARGE_CENTS || groups.size != 2 || groups.map(&:out?).uniq.size != 2
        next if (groups[0].date - groups[1].date).to_i.abs > LARGE_WINDOW

        merge(groups, "far")
      end
    end

    def close?(one, other) = (one.date - other.date).to_i.abs <= WINDOW

    def distance(departure, arrival)
      days = (arrival.date - departure.date).to_i.abs
      return days if departure.person.nil? || arrival.person.nil?

      days + (departure.person == arrival.person ? -10 : 15)
    end

    def merge_combinations
      free.sort_by { |group| -group.cents.abs }.each do |target|
        next unless @pool.any? { |group| group.equal?(target) }

        parts = sole_combination(target)
        merge([target, *parts], "several") if parts
      end
    end

    def sole_combination(target)
      candidates = free.select do |group|
        group.out? != target.out? && group.cents.abs < target.cents.abs && close?(target, group)
      end
      return if candidates.size > MAX_CANDIDATES

      found = (2..MAX_PARTS).lazy.flat_map { |size| candidates.combination(size).lazy }
                            .select { |parts| (parts.sum(&:cents) + target.cents).zero? }.first(2)
      found.first if found.one?
    end

    # « 100 € sortis par Gaëlle, 50 € rendus » : il reste 50 € à rendre.
    def merge_partials
      free.reject(&:out?).select(&:person).sort_by(&:date).each do |arrival|
        departure = free.select { |group| group.cash_exit? && group.person == arrival.person && group.cents > arrival.cents.abs && close?(group, arrival) }
                        .min_by { |group| (arrival.date - group.date).to_i.abs }
        merge([departure, arrival], "partial") if departure
      end
    end

    # --- Les pistes ------------------------------------------------------------

    # L'autre moitié est peut-être déjà dans Claudy, à affecter, rangée dans un
    # autre compte ou arrivée après la date : le même montant, dans le même
    # sens que ce qui reste ouvert.
    def with_leads(open)
      known = groups.flat_map(&:moves).filter_map { |move| move.cash_entry&.id }
      wanted = open.reject(&:opening?)
      entries = wanted.empty? ? [] : CashEntry.joins(:cash_account).where(cash_accounts: { legal_entity_id: legal_entity.id })
                                              .where(amount_cents: wanted.map(&:cents).uniq).where.not(status: "excluded").where.not(id: known)
                                              .where(entry_date: (wanted.map(&:date).min - WINDOW)..(wanted.map(&:date).max + WINDOW))
                                              .includes(:cash_account, cash_allocations: :general_account).to_a
      open.each { |group| group.leads = group.opening? ? [] : leads_for(group, entries) }
    end

    def leads_for(group, entries)
      entries.select { |entry| lead?(group, entry) }
             .min_by(MAX_LEADS) { |entry| [entry.status == "pending" ? 0 : 1, (entry.entry_date - group.date).to_i.abs] }
    end

    def lead?(group, entry)
      return false unless entry.amount_cents == group.cents && entry.cash_account_id != group.main.cash_account&.id
      return false if (entry.entry_date - group.date).to_i.abs > WINDOW

      entry.status == "pending" || transfer?(entry)
    end

    # Une ligne déjà affectée ailleurs n'est une piste que si elle parle de
    # virement : sinon, tout paiement de 50 € en serait une.
    def transfer?(entry)
      return true if entry.cash_allocations.any? { |part| part.general_account.code.start_with?(PREFIX) }

      plain([entry.label, entry.communication, entry.counterparty_name].join(" ")).match?(/caisse|cash|coffre|retrait|stripe|virement interne/)
    end
  end
end
