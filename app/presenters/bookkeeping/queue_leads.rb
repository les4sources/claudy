module Bookkeeping
  # Les pistes de rapprochement des lignes de la file « À affecter » : un
  # séjour, un virement à un membre, une facture, une note de frais, un relevé,
  # un versement Stripe, le règlement d'un habitant. Tout est calculé pour les
  # lignes DONNÉES seulement (la page, ou une seule après un geste), et chaque
  # liste de dettes n'est chargée qu'une fois : ligne par ligne, cet écran
  # tombait en timeout (issue #202).
  #
  # Une piste n'a RIEN écrit : c'est son bouton qui affecte.
  class QueueLeads < BaseProps
    PER_KIND = 2

    def initialize(entries, view:)
      super(view: view)
      @stays = match_stays(entries)
      @payouts = Finance::MatchMemberPayouts.new.for_entries(entries)
      @invoices = Finance::MatchPurchaseInvoices.new.for_entries(entries)
      @expense_reports = Finance::MatchExpenseReports.new.for_entries(entries)
      @carrier_statements = Finance::MatchCarrierStatements.new.for_entries(entries)
      @consignment_reports = Finance::MatchConsignmentReports.new.for_entries(entries)
      @stripe_payouts = Finance::MatchStripePayouts.new.for_entries(entries)
      @settlements = Finance::MatchMemberSettlements.new.for_entries(entries)
      @sales_invoices = Finance::MatchSalesInvoices.new.for_entries(entries)
    end

    # L'indice sur une ligne repliée : la meilleure piste, dans l'ordre où elle
    # engage de l'argent ; nil sans piste.
    def hint(entry)
      if (match = @settlements[entry.id]&.first)
        "#{match.member_account.name} · #{match.already_recorded? ? 'règlement déjà encodé' : match.flow_label}"
      elsif (match = @payouts[entry.id]&.first)
        "Virement à #{match.member_account.name}"
      elsif (match = @stays[entry.id])
        "Séjour ##{match[:match].stay.id}"
      elsif (match = @invoices[entry.id]&.first)
        match.invoice.payable_label
      elsif (match = @expense_reports[entry.id]&.first)
        match.report.payable_label
      elsif (match = @consignment_reports[entry.id]&.first)
        match.report.payable_label
      elsif (match = @stripe_payouts[entry.id]&.first)
        match.payout.kind_label
      end
    end

    def for(entry)
      [stay(entry),
       *some(@payouts, entry) { |match| payout(entry, match) },
       *some(@invoices, entry) { |match| invoice(entry, match) },
       *some(@expense_reports, entry) { |match| expense_report(entry, match) },
       *some(@carrier_statements, entry) { |match| carrier_statement(entry, match) },
       *some(@consignment_reports, entry) { |match| consignment_report(entry, match) },
       *some(@stripe_payouts, entry) { |match| stripe_payout(entry, match) },
       *some(@settlements, entry) { |match| settlement(entry, match) },
       *some(@sales_invoices, entry) { |match| sales_invoice(entry, match) }].compact
    end

    private

    # Le séjour et le DÉTAIL de sa ventilation : c'est ce qui permet de voir
    # qu'on s'apprête à ranger une salle dans l'hébergement.
    def match_stays(entries)
      stays, balances = Finance::MatchStay.prechargement(entries)

      entries.each_with_object({}) do |entry, found|
        next if entry.cash_allocations.any?

        match = Finance::MatchStay.new(cash_entry: entry, open_stays: stays, soldes: balances).run!
        next if match.nil?

        lines = begin
          Finance::VentilateStay.new(stay: match.stay, amount_cents: entry.amount_cents).run!
        rescue Finance::VentilateStay::EmptyQuote, Finance::VentilateStay::MissingMapping
          nil
        end
        found[entry.id] = { match: match, lines: lines } if lines.present?
      end
    end

    def some(matches, entry, &) = matches[entry.id].to_a.first(PER_KIND).map(&)

    def euros(cents) = view.number_to_currency(cents / 100.0)
    def confidence(match) = "#{match.confidence} % de confiance"

    def lead(key, title, text: nil, reason: nil, see: nil, action: nil, **more)
      { key: key, title: title, text: text, reason: reason, see: see && { label: see[0], url: see[1] },
        action: action && { label: action[0], url: action[1] }, lines: [], settle: nil, note: nil, **more }
    end

    def reason(match) = "#{match.reason} (#{confidence(match)})"

    def stay(entry)
      found = @stays[entry.id] or return
      match = found[:match]
      stay = match.stay
      lead("stay-#{stay.id}", "Ce virement paie le séjour ##{stay.id}",
           text: customer_name(stay.customer),
           reason: "#{match.rationale} (#{confidence(match)})",
           action: ["Ventiler ce séjour", view.ventilate_finance_cash_entry_path(entry, stay_id: stay.id)],
           lines: found[:lines].map { |line| stay_line(line) })
    end

    def customer_name(customer)
      return if customer.nil?

      customer.try(:organization_name).presence || [customer.first_name, customer.last_name].compact_blank.join(" ")
    end

    def stay_line(line)
      { label: "#{line.general_account.code} #{RevenueMapping::CATEGORY_LABELS.fetch(line.category, line.category)}",
        amount_cents: line.amount_cents, team: line.team&.name }
    end

    def payout(entry, match)
      account = match.member_account
      lead("payout-#{account.id}", "Virement à #{account.name}",
           text: "#{euros(match.due_cents)} en sa faveur", reason: reason(match),
           action: ["Solder son compte", view.payout_finance_cash_entry_path(entry, member_account_id: account.id)])
    end

    def invoice(entry, match)
      invoice = match.invoice
      dated = "du #{long_date(invoice.issued_on)}"
      pay = view.pay_invoice_finance_cash_entry_path(entry, purchase_invoice_id: invoice.id)
      page = view.finance_purchase_invoice_path(invoice)
      if invoice.credit_note?
        lead("invoice-#{invoice.id}", "Remboursement de la #{invoice.payable_label.downcase_first} #{dated}",
             text: "#{euros(match.due_cents)} que nous doit #{match.third_party&.name}", reason: reason(match),
             see: ["Voir la note de crédit", page], action: ["Rapprocher ce remboursement", pay])
      else
        lead("invoice-#{invoice.id}", "Paiement de #{invoice.payable_label} #{dated}",
             text: "#{euros(match.due_cents)} dus à #{match.third_party&.name}", reason: reason(match),
             see: ["Voir la facture", page], action: ["Payer cette facture", pay])
      end
    end

    def expense_report(entry, match)
      debt("expense", "Paiement de #{match.report.payable_label}", match,
           see: ["Voir la note", view.finance_expense_report_path(match.report)],
           action: ["Payer cette note", view.pay_expense_report_finance_cash_entry_path(entry, expense_report_id: match.report.id)])
    end

    def carrier_statement(entry, match)
      statement = match.statement
      debt("carrier", "Paiement : #{statement.payable_label}", match,
           see: ["Voir le relevé", view.finance_carrier_statement_path(statement)],
           action: ["Payer ce relevé", view.pay_carrier_statement_finance_cash_entry_path(entry, carrier_statement_id: statement.id)])
    end

    def consignment_report(entry, match)
      debt("consignment", "Paiement : #{match.report.payable_label}", match,
           see: ["Voir le relevé", view.finance_consignment_report_path(match.report)],
           action: ["Payer ce relevé", view.pay_consignment_report_finance_cash_entry_path(entry, consignment_report_id: match.report.id)])
    end

    def debt(kind, title, match, see:, action:)
      lead("#{kind}-#{action[1]}", title, text: "#{euros(match.due_cents)} dus à #{match.beneficiary}", reason: reason(match), see: see, action: action)
    end

    # En mode « par versement », le rapprochement demanderait une ventilation
    # algébrique que `CashAllocation` refuse : on le DIT plutôt que d'offrir un
    # bouton qui échouerait.
    def stripe_payout(entry, match)
      payout = match.payout
      why = reason(match)
      why += " · mode grand livre : virement interne seul" if payout.ledger?
      lead("stripe-#{payout.id}", "#{payout.kind_label} #{payout.account_label}",
           text: "#{euros(payout.amount_cents.abs)} #{payout.debit? ? 'prélevés' : 'arrivés'} le #{long_date(payout.arrival_date)}", reason: why,
           action: (["Rapprocher ce versement", view.reconcile_payout_finance_cash_entry_path(entry, stripe_payout_id: payout.id)] if payout.ledger?),
           note: ("Compte en mode « par versement » : à affecter à la main." unless payout.ledger?))
    end

    # Le règlement d'un habitant (issue #349). Déjà sur son compte, il ne reste
    # qu'à relier la ligne. Sinon le POSTE se choisit ici, avant d'enregistrer :
    # rangé au mauvais endroit, un règlement crée une dette imaginaire d'un côté
    # et une avance imaginaire de l'autre.
    def settlement(entry, match)
      account = match.member_account
      recorded = match.already_recorded?
      text = if recorded then "#{euros(match.recorded_cents)} déjà encodés (#{match.flow_label})"
             elsif match.due_cents.positive? then "#{euros(match.due_cents)} dus"
             else "rien de dû, versé d’avance"
             end
      lead("settlement-#{account.id}", "Règlement de #{account.name}",
           text: text, reason: recorded ? match.reason : reason(match), see: ["Voir le compte", view.finance_account_path(account)],
           action: [recorded ? "Relier la ligne à ce règlement" : "Enregistrer le règlement",
                    view.settle_finance_cash_entry_path(entry, member_account_id: account.id)],
           # Tout le virement par défaut (Michael, 2026-11-27) : ce qui dépasse
           # la dette du poste y reste en avance.
           settle: ({ flow: match.flow, amount_cents: entry.remaining_cents } unless recorded))
    end

    def sales_invoice(entry, match)
      invoice = match.invoice
      text = ["#{euros(invoice.total_cents)} du #{long_date(invoice.issued_on)}", invoice.customer_name.presence,
              ("reste dû #{euros(invoice.remaining_cents)}" if invoice.remaining_cents != invoice.total_cents)].compact.join(" · ")
      lead("sale-#{invoice.id}", "Facture de vente #{invoice.number}",
           text: text, reason: reason(match),
           see: ["Voir la facture", view.finance_sales_invoice_path(invoice)],
           action: ["Encaisser cette facture", view.collect_sales_invoice_finance_cash_entry_path(entry, sales_invoice_id: invoice.id)])
    end
  end
end
