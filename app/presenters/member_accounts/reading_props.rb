module MemberAccounts
  # « Lecture du compte » (`finance/accounts/retrospective`) : un compte lu par la
  # personne dont c'est le compte. Tous les chiffres viennent de `Retrospective`.
  # Chaque poste garde sa couleur d'un bout à l'autre de la page.
  class ReadingProps
    SETTLEMENTS_SHOWN = 8

    def initialize(view:, account:, reading:)
      @view = view
      @account = account
      @reading = reading
    end

    def to_props
      {
        account: { name: account.name, code: account.code, url: view.finance_account_path(account) },
        span: "#{month_name(reading.debut)} à #{month_name(reading.fin)}",
        periods: reading.periodes_disponibles.map do |period|
          { label: reading.libelle_periode(period), href: view.retrospective_finance_account_path(account, periode: period), current: period == reading.periode }
        end,
        any: reading.any?,
        spent_cents: reading.total_depense_cents,
        average_cents: reading.moyenne_mensuelle_cents,
        settled_cents: reading.total_regle_cents,
        months: months,
        channels: reading.canaux.map { |channel| { label: channel.label, color: channel.couleur, amount_cents: channel.amount_cents, share: channel.part } },
        items: reading.articles.map { |item| { name: item.name, quantity: quantity(item), amount_cents: item.amount_cents } },
        settlements: reading.reglements.reverse.first(SETTLEMENTS_SHOWN).map do |entry|
          { id: entry.id, label: entry.label.presence || "Règlement", date: I18n.l(entry.entry_date, format: "%-d %B %Y"), amount_cents: -entry.amount_cents }
        end,
        outstanding: outstanding
      }
    end

    private

    attr_reader :view, :account, :reading

    def months
      reading.mois.map do |month|
        { label: month_name(month.month), name: I18n.l(month.month, format: "%B"), year: month.month.year, total_cents: month.total_cents,
          parts: reading.canaux.filter_map { |channel| part(channel, month) } }
      end
    end

    def part(channel, month)
      cents = month.par_flow[channel.flow].to_i
      { label: channel.label, color: channel.couleur, amount_cents: cents } if cents.positive?
    end

    def outstanding
      due = reading.outstanding
      {
        total_cents: due.total_cents,
        since: (month_name(due.oldest_month) if due.oldest_month),
        postes: due.postes.map { |poste| { label: poste.label, count: poste.lignes.size, amount_cents: poste.amount_cents } },
        advances: due.avances.map { |flow, cents| { label: AccountEntry::FLOW_LABELS.fetch(flow, "Divers"), amount_cents: cents } }
      }
    end

    def quantity(item)
      return unless item.quantity.positive?

      view.number_with_precision(item.quantity, precision: 1, strip_insignificant_zeros: true)
    end

    def month_name(date) = I18n.l(date, format: "%B %Y")
  end
end
