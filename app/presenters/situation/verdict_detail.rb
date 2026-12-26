module Situation
  # Le détail d'un montant de « Peut-on dépenser ? », ouvert en fenêtre. Chaque
  # liste est celle que le verdict additionne : son total est le chiffre de la
  # carte, au centime près.
  class VerdictDetail
    PARTS = %w[incoming outgoing liabilities_later loans].freeze

    def initialize(view:, verdict:, part:)
      @view = view
      @verdict = verdict
      @treasury = verdict.treasury
      @part = part
    end

    def to_props
      { part: @part, over: @verdict.entity.name, title: title, intro: intro, when_label: when_label,
        total_cents: total_cents, groups: groups.reject { |group| group[:rows].empty? }, link: link }
    end

    private

    attr_reader :view

    def total_cents
      case @part
      when "incoming" then @verdict.incoming_cents
      when "outgoing" then @verdict.outgoing_cents
      when "liabilities_later" then @verdict.liabilities_later_cents
      when "loans" then @verdict.loans_cents
      end
    end

    def horizon = long(@treasury.horizon_end)

    def title
      { "incoming" => "À encaisser", "outgoing" => "À payer d’ici le #{horizon}",
        "liabilities_later" => "Dettes et litiges après le #{horizon}", "loans" => "Prêts reçus à rendre" }.fetch(@part)
    end

    def intro
      case @part
      when "incoming"
        "Reste dû des séjours confirmés ou pré-confirmés qui arrivent d’ici le #{horizon}, et de ceux terminés depuis moins " \
        "d’un an sans être soldés. Un paiement reçu mais jamais relié au séjour le fait compter en trop."
      when "outgoing"
        "La file « À payer », les charges fixes et les mensualités des dettes et litiges qui tombent d’ici le #{horizon}. " \
        "Une dette échue ou sans échéance compte aujourd’hui."
      when "liabilities_later"
        "Les mensualités des dettes et litiges qui tombent après le #{horizon}, pour leur montant retenu : hors de la " \
        "courbe, pas hors du compte."
      when "loans" then loans_intro
      end
    end

    def loans_intro
      text = "Ce qui reste dû au grand livre (comptes 17), compte par compte. Un compte débiteur ne réduit pas ce qu’on doit " \
             "sur les autres."
      return text unless @verdict.long_term_loans_cents.positive?

      "#{text} Les prêts à long terme (#{view.accounting_euros(@verdict.long_term_loans_cents)}) n’y sont pas : ils ne se " \
        "rendent pas dans les #{Finance::Treasury::HORIZON_DAYS} jours."
    end

    def when_label
      { "incoming" => "Attendu le", "outgoing" => "Échéance", "liabilities_later" => "Échéances",
        "loans" => "Dernier mouvement" }.fetch(@part)
    end

    def link
      case @part
      when "incoming" then books_link("Voir la trésorerie en détail", view.finance_treasury_path)
      when "outgoing" then books_link("Ouvrir la file « À payer »", view.finance_payables_path)
      when "liabilities_later" then books_link("Ouvrir les dettes et litiges", view.finance_liabilities_path)
      end
    end

    def books_link(label, path) = ({ label: label, url: path } if books?)

    def books? = view.section_readable?(:accounting)

    def groups
      case @part
      when "incoming"
        [group("Séjours passés pas encore soldés", @treasury.late_receivables.map { |r| receivable(r) }),
         group("Séjours des #{Finance::Treasury::HORIZON_DAYS} prochains jours", @treasury.receivables_in_horizon.map { |r| receivable(r) })]
      when "outgoing"
        fixed, rest = @treasury.outflows_in_horizon.partition(&:recurring?)
        debts, payables = rest.partition(&:liability?)
        [group("Factures et dettes (file « À payer »)", payables.map { |o| outflow(o) }),
         group("Charges fixes", fixed.map { |o| outflow(o) }),
         group("Dettes et litiges sans facture", debts.map { |o| outflow(o) })]
      when "liabilities_later"
        by_liability = @treasury.liability_outflows_beyond_horizon.group_by(&:liability)
        [group("Dettes et litiges", by_liability.map { |liability, rows| later(liability, rows) })]
      when "loans"
        @verdict.short_term_loan_accounts.map { |account, lenders| loan_account(account, lenders) }
      end
    end

    # `total_cents` d'un groupe : ce que le verdict en retient.
    def group(label, rows, total: rows.sum { |row| row[:amount_cents] }, url: nil, warning: nil)
      { label: label, rows: rows, total_cents: total, url: url, warning: warning }
    end

    def row(key, label, amount_cents, url: nil, stay: false, badge: nil, sub: nil, date: nil)
      { key: key, label: label, amount_cents: amount_cents, url: url, stay: stay, badge: badge, sub: sub, when: date }
    end

    def receivable(receivable)
      stay = receivable.stay
      row("stay-#{stay.id}", stay.decorate.display_name.presence || "Séjour ##{stay.id}", receivable.amount_cents,
          url: view.stay_path(stay), stay: true,
          sub: [stay.arrival_date, stay.departure_date].compact.map { |date| long(date) }.join(" → "),
          date: receivable.due_on < @treasury.today ? "En retard" : long(receivable.due_on))
    end

    def outflow(outflow)
      date = long(outflow.due_on)
      if outflow.liability?
        liability = outflow.liability
        row("liability-#{liability.id}-#{outflow.due_on}", liability.label, outflow.amount_cents,
            badge: liability.kind_label, sub: liability.third_party&.name, date: date,
            url: books_url(view.edit_finance_liability_path(liability)))
      elsif outflow.recurring?
        expense = outflow.recurring_expense
        row("expense-#{expense.id}-#{outflow.due_on}", expense.label, outflow.amount_cents,
            url: books_url(view.edit_finance_recurring_expense_path(expense)), sub: expense.third_party&.name, date: date)
      else
        payable = outflow.payable
        row("payable-#{payable.class.name}-#{payable.id}", payable.payable_label, outflow.amount_cents,
            url: books_url(payable.payable_path), sub: payable.payable_beneficiary.presence, date: date)
      end
    end

    # Une ligne par dette, ses échéances restantes résumées.
    def later(liability, rows)
      dates = rows.map(&:due_on).sort
      date = dates.one? ? long(dates.first) : "#{dates.size} mensualités, du #{long(dates.first)} au #{long(dates.last)}"
      row("liability-#{liability.id}", liability.label, rows.sum(&:amount_cents),
          badge: liability.kind_label, sub: liability.third_party&.name, date: date,
          url: books_url(view.edit_finance_liability_path(liability)))
    end

    # Le sous-total d'un compte est ce que le verdict retire. Un compte débiteur
    # reste affiché, à zéro, pour qu'on le vérifie.
    def loan_account(account, lenders)
      owed = lenders.sum(&:owed_cents)
      rows = lenders.sort_by { |lender| [-lender.owed_cents, lender.name] }.map { |lender| loan(account, lender) }
      ledger = view.finance_ledger_path(general_account_id: account.id, legal_entity_id: @verdict.entity.id)
      warning = "Solde débiteur de #{exact(-owed)} : ne compte pas, à vérifier" if owed.negative?
      group("#{account.code} #{account.name}", rows, total: [owed, 0].max, url: books_url(ledger), warning: warning)
    end

    def loan(account, lender)
      sub = "emprunté #{exact(lender.borrowed_cents)}, remboursé #{exact(lender.repaid_cents)}"
      sub += " · prêteur non nommé sur la ligne" unless lender.named?
      row("lender-#{account.id}-#{lender.name}", lender.name, lender.owed_cents, sub: sub, date: long(lender.last_movement_on))
    end

    def books_url(path) = (path if books?)

    def exact(cents) = view.number_to_currency(cents / 100.0, unit: "€")

    def long(date) = I18n.l(date, format: "%-d %B %Y")
  end
end
