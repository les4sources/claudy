module MemberAccounts
  # Les comptes courants : la liste, la fiche d'un compte (frise de l'année,
  # « À régler », grand livre replié) et le formulaire (`finance/accounts/*`).
  # Tous les montants partent en centimes ; aucun n'est calculé ici.
  class PageProps
    FILTERS = { "active" => "Actifs", "inactive" => "Inactifs", "all" => "Tous" }.freeze
    # Le statut d'un mois, en forme et en mots.
    MONTH_STATUSES = { regle: "ok", partiel: "pre", en_attente: "todo", en_cours: "wait", avance: "ok", rien: "off", a_venir: "off" }.freeze

    def initialize(view:)
      @view = view
    end

    # `accounts` : passés par `Summary`, solde et dernière écriture préchargés.
    def index(accounts, filter:)
      {
        accounts: accounts.map do |account|
          identity(account).merge(people: people(account), last_entry_on: long_date(account.last_entry_on))
        end,
        filters: FILTERS.map { |value, label| { label: label, href: view.finance_accounts_path(filter: value), current: value == filter } },
        urls: { new: view.new_finance_account_path, households: view.finance_households_path }
      }
    end

    def show(account, outstanding:, strip:)
      {
        account: identity(account).merge(
          opening_balance_cents: account.opening_balance_cents,
          opening_balance_on: long_date(account.opening_balance_on)
        ),
        strip: strip_props(account, strip),
        outstanding: outstanding_props(account, outstanding),
        credits: credits(outstanding),
        ledger: GroupedLedger.new(account.account_entries.recent_first.includes(:account_settlement)).groupes.map { |group| group_props(account, group) },
        choices: {
          flows: options(AccountEntry::FLOWS, AccountEntry::FLOW_LABELS),
          methods: options(AccountSettlement::METHODS, AccountSettlement::METHOD_LABELS),
          channels: options(AccountSettlement::CHANNELS, AccountSettlement::CHANNEL_LABELS)
        },
        today: Date.current.iso8601,
        urls: {
          index: view.finance_accounts_path, show: view.finance_account_path(account),
          reading: view.retrospective_finance_account_path(account), edit: view.edit_finance_account_path(account),
          settlements: view.finance_account_settlements_path(account), entries: view.finance_account_entries_path(account)
        }
      }
    end

    # Ce qui reste à payer d'un poste APRÈS lettrage : une consommation à moitié
    # réglée y figure pour ce qu'il en reste, sinon la colonne ne ferait pas le
    # total du poste.
    def poste(poste)
      {
        kind: "poste",
        title: poste.label,
        since: long_date(poste.oldest_on),
        count: poste.lignes.size,
        total_cents: poste.amount_cents,
        months: poste.par_mois.map do |month, lines|
          { label: month_name(month), total_cents: lines.sum(&:amount_cents), lines: lines.each_with_index.map { |line, index| line_props(line, index) } }
        end
      }
    end

    # Une case de la frise. `lines` : `[ligne facturée, ce qu'il en reste]`.
    def month(kase, lines)
      {
        kind: "month",
        title: "#{AccountEntry::FLOW_LABELS.fetch(kase.flow, 'Divers')}, #{month_name(kase.mois).downcase}",
        status: status(kase.etat),
        billed_cents: kase.facture_cents,
        settled_cents: kase.regle_cents,
        remaining_cents: kase.reste_cents,
        lines: lines.each_with_index.map { |(line, remaining), index| line_props(line, index).merge(remaining_cents: remaining) }
      }
    end

    def form(account)
      {
        account: {
          name: account.name.to_s, kind: account.kind, household_id: account.household_id.to_s, human_id: account.human_id.to_s,
          contact_email: account.contact_email.to_s, opening_balance_cents: account.opening_balance_cents,
          opening_balance_on: account.opening_balance_on&.iso8601.to_s, active: account.active?, on_bar_sheet: account.on_bar_sheet?
        },
        title: account.name_was,
        kinds: options(MemberAccount::KINDS, MemberAccount::KIND_LABELS),
        households: Household.ordered.map { |household| { value: household.id.to_s, label: household.name } },
        people: Human.including_inactive.order(:name).map { |human| { id: human.id, name: human.name.to_s, inactive: human.inactive? } },
        urls: { index: view.finance_accounts_path, show: (view.finance_account_path(account) if account.persisted?) }
      }
    end

    private

    attr_reader :view

    def identity(account)
      {
        id: account.id, name: account.name, kind: account.kind, active: account.active?,
        anchor: anchor(account),
        balance_cents: account.balance_cents, url: view.finance_account_path(account)
      }
    end

    # Les visages d'un compte : les adultes du ménage, ou la personne. Une entité
    # n'en a pas.
    def people(account)
      case account.kind
      when "household"
        adults = account.household.household_members.select { |member| member.kind == "adult" && member.active_on?(Date.current) }
        adults.sort_by(&:id).map { |member| AvatarProps.for(member.human, name: member.name) }
      when "human" then [AvatarProps.for(account.human, name: account.name)]
      else []
      end
    end

    # « Ménage · Famille Dupont », et « Ménage » seul quand le compte porte le
    # même nom que lui.
    def anchor(account)
      household = account.household&.name if account.kind == "household"
      [account.kind_label, (household unless household == account.name)].compact.join(" · ")
    end

    def strip_props(account, strip)
      {
        year: strip.annee,
        previous: (year_link(account, strip.annee_precedente) if strip.annee_precedente),
        next: (year_link(account, strip.annee_suivante) if strip.annee_suivante),
        months: strip.mois.map { |month| { label: I18n.l(month, format: "%B"), current: month == strip.mois_en_cours } },
        rows: strip.rangs.map { |row| { flow: row.flow, label: row.label, cells: row.cases.map { |kase| cell_props(account, row, kase) } } },
        legend: YearStrip::ETATS.keys.map { |state| { state: state, **status(state) } }
      }
    end

    def year_link(account, year) = { year: year, url: view.finance_account_path(account, annee: year) }

    def cell_props(account, row, kase)
      {
        state: kase.etat, **status(kase.etat),
        month: month_name(kase.mois).downcase,
        amount_cents: cell_amount(kase),
        remaining_cents: (kase.reste_cents if kase.detail? && kase.etat != :regle),
        settled_share: (kase.detail? ? (kase.regle_cents * 100.0 / kase.facture_cents).round : nil),
        url: (view.mois_finance_account_path(account, flow: row.flow, mois: kase.mois.strftime("%Y-%m")) if kase.detail?)
      }
    end

    # Le chiffre d'une case : ce qui a été facturé quand c'est réglé, l'avance
    # versée, sinon ce qui reste.
    def cell_amount(kase)
      return kase.avance_cents if kase.etat == :avance
      return unless kase.detail?

      kase.etat == :regle ? kase.facture_cents : kase.reste_cents
    end

    def outstanding_props(account, outstanding)
      {
        total_cents: outstanding.total_cents,
        since: (month_name(outstanding.oldest_month).downcase if outstanding.oldest_month),
        advance_cents: outstanding.advance_cents,
        postes: outstanding.postes.map do |poste|
          { flow: poste.flow, label: poste.label, count: poste.lignes.size, amount_cents: poste.amount_cents,
            url: view.poste_finance_account_path(account, flow: poste.flow) }
        end,
        advances: outstanding.avances.map { |flow, cents| { label: AccountEntry::FLOW_LABELS.fetch(flow, "Divers"), amount_cents: cents } }
      }
    end

    # D'où vient ce qui est « En sa faveur » : les versements que rien n'a encore
    # consommés, poste par poste. Leur somme, moins ce qui reste à régler, vaut
    # le solde affiché.
    def credits(outstanding)
      outstanding.versements_en_avance.map do |flow, payments|
        {
          label: AccountEntry::FLOW_LABELS.fetch(flow, "Divers"),
          amount_cents: payments.sum(&:reste_cents),
          lines: payments.each_with_index.map do |payment, index|
            { key: "#{index}-#{payment.ligne.cle}", date: long_date(payment.ligne.entry_date), label: payment.ligne.label,
              communication: payment.ligne.communication, amount_cents: payment.reste_cents, paid_cents: payment.verse_cents }
          end
        }
      end
    end

    def group_props(account, group)
      {
        key: group.cle,
        period: group.replie? ? month_name(group.month) : long_date(group.entree.entry_date),
        label: group.label,
        channel: group.libelle_canal,
        communication: group.communication,
        amount_cents: group.amount_cents,
        entries: group.entries.map { |entry| entry_props(account, entry) }
      }
    end

    def entry_props(account, entry)
      { id: entry.id, date: long_date(entry.entry_date), label: entry.label.presence || "Sans libellé", detail: quantity(entry),
        amount_cents: entry.amount_cents, locked: entry.locked?, url: view.finance_account_entry_path(account, entry) }
    end

    def line_props(line, index)
      { key: "#{index}-#{line.cle}", date: long_date(line.entry_date), label: line.label, detail: quantity(line), amount_cents: line.amount_cents }
    end

    # « 5 × 8,00 € » : une bouteille à 40 € ou cinq à 8 €, ce n'est pas pareil.
    def quantity(line)
      return if line.quantity.blank? || line.unit_price_cents.blank?

      count = view.number_with_precision(line.quantity, precision: 3, strip_insignificant_zeros: true)
      "#{count} × #{view.number_to_currency(line.unit_price_cents / 100.0)}"
    end

    def status(state) = { shape: MONTH_STATUSES.fetch(state), label: YearStrip::ETATS.fetch(state) }
    def options(values, labels) = values.map { |value| { value: value, label: labels.fetch(value, value) } }
    def long_date(date) = date && I18n.l(date, format: "%-d %B %Y")
    def month_name(date) = I18n.l(date, format: "%B %Y").upcase_first
  end
end
