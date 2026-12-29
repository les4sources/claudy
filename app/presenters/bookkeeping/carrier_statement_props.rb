module Bookkeeping
  # Les relevés des porteurs d'activité : ce qu'on doit à chacun, et la fiche
  # d'un relevé.
  class CarrierStatementProps < BaseProps
    STATUSES = { "draft" => "wait", "issued" => "todo", "invoiced" => "ok", "paid" => "ok" }.freeze

    def index(rows, period:)
      from, to = period
      {
        carriers: rows.map { |row| carrier(**row) },
        period: { from: field(from), to: field(to) },
        urls: { create: view.finance_carrier_statements_path, outcomes: view.outcomes_experience_bookings_path,
                year: (view.carrier_reports_path if view.section_readable?(:full)) }
      }
    end

    def sheet(statement, candidates:)
      path = view.finance_carrier_statement_path(statement)
      {
        statement: {
          person: statement.human.name, period: statement.period_label, reference: statement.reference, status: status(statement),
          stage: statement.status, title: statement.title, total_cents: statement.total_fee_cents, net_cents: statement.net_cents,
          vat: ({ label: statement.vat_label, cents: statement.vat_cents } if statement.vat?), remaining_cents: statement.remaining_cents,
          sent_on: long_date(statement.sent_at&.to_date), recipient_email: statement.recipient_email,
          payee: (statement.payee_name if statement.paid_through?), settled: statement.payable_settled?,
          person_share_cents: statement.person_share_cents
        },
        lines: lines(statement), payments: payments(statement), candidates: candidates.map { |entry| candidate(entry) },
        repost: repost(statement), reopen: reopen(statement),
        invoicing: invoicing(statement),
        urls: { index: view.finance_carrier_statements_path, self: path, issue: view.issue_finance_carrier_statement_path(statement),
                pay: view.pay_finance_carrier_statement_path(statement), payables: view.finance_payables_path,
                public_page: (view.public_carrier_statement_path(statement.token) unless statement.draft?) }
      }
    end

    private

    def status(statement) = { kind: STATUSES.fetch(statement.status), label: statement.status_label }

    def carrier(human:, selection:, statements:)
      payee = human.carrier_payee
      {
        id: human.id, name: human.name, payee: payee&.name, no_email: (payee || human).email.blank?, pending_cents: selection.total_fee_cents,
        pending: (selection.bookings.map do |booking|
          { id: "activite-#{booking.id}", date: long_date(booking.experience_availability&.available_on), activity: booking.experience&.name,
            fee_cents: booking.carrier_fee_cents.to_i, url: view.experience_booking_path(booking) }
        end + selection.meals.map { |order| pending_meal(order) }),
        statements: statements.map do |statement|
          { id: statement.id, period: statement.period_label, total_cents: statement.total_fee_cents, status: status(statement),
            url: view.finance_carrier_statement_path(statement) }
        end
      }
    end

    def pending_meal(order)
      { id: "repas-#{order.id}", date: long_date(order.date), activity: CarrierStatements::Generate.meal_label(order),
        fee_cents: order.cook_fee_effective_cents, url: view.edit_kitchen_order_path(order) }
    end

    def source_url(line)
      return view.experience_booking_path(line.experience_booking_id) unless line.meal?

      view.edit_kitchen_order_path(line.meal_order_id) if line.meal_order
    end

    def lines(statement)
      statement.carrier_statement_lines.chronological.map do |line|
        { id: line.id, date: long_date(line.occurred_on), label: line.display_label, fee_cents: line.fee_cents.to_i,
          source_url: source_url(line), url: view.finance_carrier_statement_line_path(statement, line) }
      end
    end

    def payments(statement)
      statement.cash_allocations.includes(:cash_entry).order(:id).map do |allocation|
        entry = allocation.cash_entry
        { id: allocation.id, date: long_date(entry.entry_date), counterparty: counterparty(entry), cents: allocation.amount_cents.abs,
          url: view.finance_cash_entry_path(entry) }
      end
    end

    # Une ligne sortante qui l'a peut-être déjà payé : cherchable par nom,
    # communication ou montant.
    def candidate(entry)
      { value: entry.id.to_s,
        label: [long_date(entry.entry_date), view.humanized_money_with_symbol(entry.amount), counterparty(entry), entry.communication.presence]
          .compact.join(" · ").truncate(140) }
    end

    def counterparty(entry) = entry.counterparty_name.presence || entry.label

    # Payé par un autre tiers depuis l'émission : la dette est encore au nom de
    # l'ancien.
    def repost(statement)
      service = CarrierStatements::Repost.new(statement: statement)
      return unless service.needed?

      { from: statement.payee_name, to: service.target_name, url: view.repost_finance_carrier_statement_path(statement) }
    end

    # La facture du tiers payé qui comprend déjà ces prestations, ou celles
    # parmi lesquelles la choisir.
    def invoicing(statement)
      invoice = statement.purchase_invoice
      return if statement.paid? || (invoice.nil? && statement.cash_allocations.any?)

      choices = invoice ? [] : CarrierStatements::LinkInvoice.candidates(statement).includes(:third_party)
      return if invoice.nil? && choices.empty?

      {
        linked: invoice && { label: invoice.reference, total_cents: invoice.total_cents, status: invoice.status_label,
                             date: long_date(invoice.issued_on), url: view.finance_purchase_invoice_path(invoice) },
        choices: choices.map { |candidate| invoice_choice(candidate) },
        url: view.link_invoice_finance_carrier_statement_path(statement)
      }
    end

    def invoice_choice(invoice)
      { value: invoice.id.to_s,
        label: [invoice.reference, long_date(invoice.issued_on), view.humanized_money_with_symbol(Money.new(invoice.total_cents, "EUR"))].join(" · ") }
    end

    def reopen(statement)
      return unless statement.issued? || statement.invoiced?

      { refusal: CarrierStatements::Reopen.new(statement: statement).refusal, url: view.reopen_finance_carrier_statement_path(statement) }
    end
  end
end
