module Situation
  # La Situation financière en props React : les structures côte à côte sur
  # trois horizons, puis ce qu'il faut trancher ensemble. Tous les chiffres
  # viennent de `Finance::Overview`, qui lit les briques existantes ; ici, on ne
  # fait que les dire.
  #
  # Un lien vers la Comptabilité n'est donné qu'à qui peut l'ouvrir : pour les
  # autres, `url` est nul et la page montre le même texte, sans porte.
  class PageProps
    # Le feu d'une structure : la forme et le mot de « Peut-on dépenser ? ».
    LIGHTS = {
      "oui" => [:ok, "Peut dépenser"],
      "prudence" => [:todo, "Prudence"],
      "non" => [:no, "Pas de dépense nouvelle"],
      "inconnu" => [:off, "Pas suivie ici"]
    }.freeze

    LEVELS = { no: [:no, "À traiter"], warn: [:todo, "À surveiller"], info: [:off, "À savoir"] }.freeze

    # Les mots de la page, dits sans jargon : un administrateur qui n'a jamais
    # ouvert un grand livre doit pouvoir lire chaque chiffre.
    GLOSSARY = [
      ["En banque", "L’argent sur les comptes bancaires et dans la caisse, tel que le dernier relevé (ou le dernier " \
                    "comptage) l’affirme. Un compte jamais vérifié n’y est pas."],
      ["Résultat", "Ce qui est rentré (ventes, séjours, dons) moins ce qui est sorti (achats, services, salaires) " \
                   "depuis le début de l’exercice. Négatif : la structure a dépensé plus qu’elle n’a reçu."],
      ["Ce qu’elle doit encore", "Les dettes et litiges sans facture (une taxe réclamée…) et les prêts reçus qui " \
                                 "restent à rendre. Les factures courantes sont dans « Va sortir »."],
      ["Va rentrer, va sortir", "Les trois mois qui viennent : les soldes des séjours confirmés d’un côté ; les " \
                                "factures, les charges fixes et les mensualités des dettes de l’autre."],
      ["Au plus bas", "Le moment où, si tout se passe comme prévu, il restera le moins d’argent en banque. Sous zéro, " \
                      "il faudra trouver de l’argent avant cette date."],
      ["Prêt à court terme, à long terme", "Un prêt à court terme peut être réclamé à tout moment : l’argent est en " \
                                           "banque, mais il n’est pas à la structure. Un prêt à long terme (certificats…) " \
                                           "ne se rend pas dans l’année."],
      ["Ce qu’elle vaut", "Tout ce qu’elle possède (bâtiments, matériel, argent, ce qu’on lui doit) moins tout ce " \
                          "qu’elle doit. C’est le « fonds propres » du bilan ; négatif, ses dettes dépassent ses avoirs."],
      ["Mouvement pas classé", "Une ligne de banque ou de caisse que personne n’a encore rangée (quelle dépense, " \
                               "quelle recette ?). Tant qu’il en reste, les chiffres sont incomplets."],
      ["Obligation légale", "Ce que la loi impose à date fixe : déclaration de TVA, impôts, dépôt des comptes, " \
                            "assurances. Une obligation en retard peut coûter une amende."]
    ].freeze

    # En vue d'ensemble, les premières obligations seulement ; toutes sur la
    # page d'une structure.
    DEADLINES_SHOWN = 3

    def initialize(view:, overview:, focus: nil, reliability: Finance::Reliability.new)
      @view = view
      @overview = overview
      @focus = focus
      @reliability = reliability
    end

    def show
      signals = @overview.signals(only: @focus)
      { over: [@focus&.entity&.name, day(Date.current, year: true)].compact.join(" · "),
        focused: full?,
        entities: entities,
        reliability: { pending: @reliability.pending?, text: reliability_text },
        horizon: day(Date.current + Finance::Treasury::HORIZON_DAYS),
        healths: (@focus ? [@focus] : @overview.entities).map { |health| health(health) },
        signals: signals.map { |signal| signal(signal) },
        glossary: GLOSSARY.map { |word, definition| { word: word, definition: definition } } }
    end

    private

    attr_reader :view

    def full? = @focus.present?

    def entities
      [{ label: "Toutes", href: view.finance_situation_path, current: !full? }] +
        @overview.entities.map do |health|
          { label: health.entity.form_label, href: view.finance_situation_path(entity: health.entity.id),
            current: health == @focus, title: health.entity.name }
        end
    end

    # D'où viennent les chiffres : le dernier mois arrêté, et ce qui attend
    # encore d'être classé. Sans cela, une estimation passe pour un fait.
    def reliability_text
      closed = @reliability.closed_through
      start = closed ? "Chiffres arrêtés au #{day(closed, year: true)}" : "Aucun mois arrêté pour l’instant"
      return "#{start}. Toutes les lignes de banque et de caisse sont classées." unless @reliability.pending?

      count = @reliability.pending_count
      "#{start}. #{plural(count, 'ligne')} de banque ou de caisse pas encore classée#{'s' if count > 1} " \
        "(#{euros(@reliability.pending_cents)}) : les chiffres du mois en cours peuvent encore bouger."
    end

    def health(health)
      entity = health.entity
      kind, label = LIGHTS.fetch(health.status)
      { id: entity.id, name: entity.name, form: entity.form_label,
        short: view.accounting_entity_short(entity),
        status: { kind: kind, label: label },
        phrase: phrase(health),
        url: (view.finance_situation_path(entity: entity.id) unless full?),
        today: today_figures(health),
        pending: pending_text(health),
        calculation: (calculation(health.verdict) if full? && known?(health)),
        soon: soon(health),
        later: later_figures(health),
        owed: full? ? owed(health) : [] }
    end

    def known?(health) = health.tracked? && health.verdict.verdict != "inconnu"

    def phrase(health)
      return ["Claudy ne suit encore aucun compte bancaire de cette structure : son argent ne se lit pas ici.", nil, nil] unless health.tracked?

      view.accounting_phrase(health.verdict)
    end

    # --- Aujourd'hui -------------------------------------------------------

    def today_figures(health)
      [balance_figure(health), result_figure(health), owed_figure(health)]
    end

    def balance_figure(health)
      return unknown("balance", "En banque", "aucun solde vérifié") unless known?(health)

      treasury = health.treasury
      old = treasury.as_of && (treasury.today - treasury.as_of).to_i > 7
      as_of = view.accounting_as_of(treasury).delete_prefix("disponibles, ")
      figure("balance", "En banque", euros(health.balance_cents), stale: old.present?, notes: [as_of])
    end

    def result_figure(health)
      unless health.books?
        return unknown("result", "Résultat de l’année", "Pas de comptes de l’exercice dans Claudy : le comptable les tient.")
      end

      before = health.previous_result_cents
      figure("result", "Résultat depuis le #{day(health.year_start)}", signed(health.result_cents),
             negative: health.result_cents.negative?,
             notes: ["#{euros(health.revenue_cents)} rentrés, #{euros(health.expense_cents)} sortis",
                     ("l’an dernier à la même date : #{signed(before)}" unless before.nil?)])
    end

    def owed_figure(health)
      parts = []
      parts << "#{euros(health.loans_cents)} de prêts" if health.loans_cents.positive?
      parts << "#{euros(health.liabilities_cents)} de dettes et litiges" if health.liabilities_cents.positive?
      figure("owed", "Ce qu’elle doit encore", euros(health.owed_cents),
             notes: [parts.any? ? parts.join(", ") : "ni prêt ni dette sans facture"])
    end

    def pending_text(health)
      count = health.pending_count
      return nil unless count.positive?

      "#{plural(count, 'mouvement')} pas encore classé#{'s' if count > 1} : ces chiffres sont incomplets."
    end

    # Le calcul derrière le verdict. Un montant qui a une liste derrière
    # (`detail`) l'ouvre en fenêtre.
    def calculation(verdict)
      rows = [
        { label: "Solde vérifié", cents: verdict.balance_cents },
        { label: "+ À encaisser (séjours confirmés)", cents: verdict.incoming_cents, detail: "incoming" },
        ({ label: "dont séjours passés pas encore soldés", cents: verdict.late_cents, kind: "sub" } if verdict.late_cents.positive?),
        { label: "− À payer (#{Finance::Treasury::HORIZON_DAYS} jours, factures, charges fixes, dettes)",
          cents: verdict.outgoing_cents, detail: "outgoing" },
        if verdict.liabilities_later_cents.positive?
          { label: "− Dettes et litiges plus tard", cents: verdict.liabilities_later_cents, detail: "liabilities_later" }
        end,
        { label: "− Prêts reçus à rendre (hors long terme)", cents: verdict.loans_cents, detail: "loans" },
        { label: "Marge", cents: verdict.margin_cents, kind: "total" },
        { label: "Réserve : un mois de charges fixes", cents: verdict.reserve_cents, kind: "sub" }
      ].compact
      { rows: rows.map { |row| calculation_row(row) }, reserves: verdict.reserves }
    end

    def calculation_row(row)
      { label: row[:label], value: euros(row[:cents]), kind: row[:kind], detail: (row[:detail] unless row[:cents].zero?) }
    end

    # --- Les trois prochains mois ------------------------------------------

    def soon(health)
      shown = full? ? health.deadlines : health.deadlines.first(DEADLINES_SHOWN)
      { chart: (chart(health) if known?(health)),
        figures: known?(health) ? soon_figures(health) : [],
        treasury_url: (books_url(view.finance_treasury_path) if health.tracked? && health.entity.form == "foundation"),
        deadlines: shown.map { |deadline| deadline(deadline) },
        more: health.deadlines.size - shown.size,
        deadlines_url: books_url(view.finance_compliance_deadlines_path) }
    end

    def soon_figures(health)
      low = health.lowest_point
      at_the_end = health.horizon_balance_cents
      [flow_figure("incoming", "Va rentrer", "+", health.incoming_cents, "soldes des séjours confirmés"),
       flow_figure("outgoing", "Va sortir", "−", health.outgoing_cents, "factures, charges fixes, dettes"),
       figure("lowest", "Au plus bas", euros(low.balance_cents),
              negative: low.balance_cents.negative?, notes: [low.date == health.today ? "aujourd’hui" : "le #{day(low.date)}"]),
       figure("horizon", "Le #{day(health.today + Finance::Treasury::HORIZON_DAYS)}", euros(at_the_end),
              negative: at_the_end.negative?, notes: ["en banque si tout se passe comme prévu"])]
    end

    # Ce qui rentre ou sort : au-dessus de zéro, le montant ouvre sa liste.
    def flow_figure(key, label, sign, cents, note)
      return figure(key, label, euros(0), notes: [note]) unless cents.positive?

      figure(key, label, "#{sign}#{euros(cents)}", notes: [note], detail: key)
    end

    def chart(health)
      Charts::BalanceLineComponent.new(history: health.treasury.history, projection: health.treasury.projection,
                                       today: health.treasury.today, lowest: health.lowest_point, compact: true).to_props
    end

    # Une échéance dit ce qu'elle coûte quand sa facture est là, sinon son état.
    def deadline(deadline)
      amount = deadline.purchase_invoice&.amount_cents.to_i
      status =
        if deadline.overdue? then { kind: "no", label: "En retard" }
        elsif amount.positive? then nil
        elsif deadline.effective_status == "in_progress" then { kind: "pre", label: "En cours" }
        else { kind: "todo", label: "À préparer" }
        end
      { id: deadline.id, title: deadline.display_title, date: day(deadline.due_on), late: deadline.overdue?,
        status: status, amount: (euros(amount) if status.nil?),
        url: books_url(view.finance_compliance_deadline_path(deadline)) }
    end

    # --- Plus loin ---------------------------------------------------------

    def later_figures(health)
      [budget_figure(health), next_budget_figure(health), loans_figure(health), liabilities_figure(health), equity_figure(health)]
    end

    def budget_figure(health)
      year = health.today.year
      return unknown("budget", "Budget #{year}", "pas de budget voté pour #{year}") unless health.budget?

      planned = health.budget.budget
      notes = ["prévu : #{euros(planned.revenue_cents)} de recettes, #{euros(planned.expense_cents)} de dépenses"]
      notes << "réel à ce jour : #{signed(health.result_cents)}" if health.books?
      figure("budget", "Budget #{year}", signed(planned.net_cents),
             negative: planned.net_cents.negative?, url: budget_url(health, year), notes: notes)
    end

    def next_budget_figure(health)
      year = health.next_year
      url = budget_url(health, year)
      unless health.next_budget?
        note = "brouillon prérempli avec les 12 derniers mois"
        return figure("next-budget", "Budget #{year}", "À préparer", muted: true, url: url, notes: [note])
      end

      planned = health.next_budget.budget
      note = "#{euros(planned.revenue_cents)} de recettes, #{euros(planned.expense_cents)} de dépenses prévues"
      figure("next-budget", "Budget #{year}", signed(planned.net_cents),
             negative: planned.net_cents.negative?, url: url, notes: [note])
    end

    def loans_figure(health)
      parts = []
      parts << "#{euros(health.short_term_loans_cents)} à court terme" if health.short_term_loans_cents.positive?
      parts << "#{euros(health.long_term_loans_cents)} à long terme" if health.long_term_loans_cents.positive?
      figure("loans", "Prêts à rendre", euros(health.loans_cents), notes: [parts.any? ? parts.join(", ") : "aucun prêt en cours"])
    end

    def liabilities_figure(health)
      count = health.liabilities.size
      note = count.positive? ? "#{plural(count, 'dette')} ou litige#{'s' if count > 1} sans facture en tout" : "aucune dette sans facture"
      figure("liabilities-later", "Dettes après trois mois", euros(health.liabilities_later_cents), notes: [note])
    end

    def equity_figure(health)
      cents = health.equity_cents
      return unknown("equity", "Ce qu’elle vaut", "pas de bilan dans Claudy") if cents.nil?

      note = cents.negative? ? "elle doit plus qu’elle ne possède (bilan provisoire)" : "ce qu’elle possède moins ce qu’elle doit (bilan provisoire)"
      figure("equity", "Ce qu’elle vaut", euros(cents),
             negative: cents.negative?, notes: [note], url: books_url(view.finance_annual_accounts_path))
    end

    def owed(health)
      health.liabilities.map { |liability| owed_liability(liability) } +
        health.lenders.map { |lender| owed_lender(health, lender) }
    end

    def owed_liability(liability)
      { key: "liability-#{liability.id}", label: liability.label, amount: euros(liability.remaining_cents),
        sub: ["Dette ou litige sans facture", (I18n.l(liability.expected_on, format: "%B %Y") if liability.expected_on)].compact.join(" · "),
        url: books_url(view.finance_liabilities_path) }
    end

    def owed_lender(health, lender)
      { key: "lender-#{lender.account.id}-#{lender.name}", label: lender.named? ? "Prêt de #{lender.name}" : lender.name,
        amount: euros(lender.owed_cents), sub: "#{lender.account.code} · #{lender.long_term? ? 'long terme' : 'court terme'}",
        url: books_url(view.finance_ledger_path(general_account_id: lender.account.id, legal_entity_id: health.entity.id)) }
    end

    # --- À trancher --------------------------------------------------------

    def signal(signal)
      kind, label = LEVELS.fetch(signal.level)
      { level: signal.level, status: { kind: kind, label: label }, entity: (signal.entity.form_label unless full?),
        text: signal.text, url: view.situation_signal_path(signal) }
    end

    # --- Les mots ----------------------------------------------------------

    def figure(key, label, value, notes: [], url: nil, detail: nil, negative: false, muted: false, stale: false)
      { key: key, label: label, value: value, notes: notes.compact, url: url, detail: detail,
        negative: negative, muted: muted, stale: stale }
    end

    # Ce que Claudy ne sait pas, la carte le dit au lieu d'un chiffre trompeur.
    def unknown(key, label, note) = figure(key, label, nil, notes: [note])

    def budget_url(health, year) = books_url(view.finance_budget_path(entity_id: health.entity.id, year: year))

    def books_url(path) = (path if view.section_readable?(:accounting))

    def euros(cents) = view.accounting_euros(cents)

    # « +1 200 € », « −3 400 € » : un résultat se lit avec son signe.
    def signed(cents) = cents.positive? ? "+#{euros(cents)}" : euros(cents)

    # « 1er janvier », « 15 mars », « 15 mars 2026 ».
    def day(date, year: false)
      number = date.day == 1 ? "1er" : date.day
      "#{number} #{I18n.l(date, format: year ? '%B %Y' : '%B')}"
    end

    def plural(count, word) = "#{count} #{word}#{'s' if count > 1}"
  end
end
