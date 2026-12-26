module Bookkeeping
  # L'échéancier comptable : la liste (le retard d'abord, puis les trente
  # prochains jours, puis le reste de l'horizon) et la fiche d'une échéance.
  class DeadlineProps < BaseProps
    # Ce qui est fait reste en bas trois mois, pour mémoire.
    RECENT_DAYS = 90
    INVOICES_SHOWN = 50

    STATUS_KINDS = { "todo" => :wait, "in_progress" => :pre, "done" => :ok, "not_applicable" => :off }.freeze

    def index(entity:)
      { groups: groups(entity).reject { |group| group[:rows].empty? },
        urls: { obligations: view.finance_compliance_obligations_path, new_obligation: view.new_finance_compliance_obligation_path } }
    end

    def show(deadline)
      obligation = deadline.compliance_obligation
      {
        deadline: row(deadline).merge(
          due_on: field(deadline.due_on), note: deadline.note.to_s, settled_by_invoice: deadline.settled_by_invoice?,
          subtitle: "#{deadline.legal_entity.name} · #{obligation.frequency_label.downcase}", proof: proof(deadline)
        ),
        invoice: invoice_props(deadline.purchase_invoice),
        invoices: candidate_invoices(deadline),
        rule: {
          title: obligation.title, frequency: obligation.frequency_label, instructions: obligation.instructions.presence,
          recipients: obligation.reminder_recipients.map(&:display_name).to_sentence.presence
        },
        urls: { index: view.finance_compliance_deadlines_path, obligation: view.edit_finance_compliance_obligation_path(obligation),
                update: view.finance_compliance_deadline_path(deadline), reopen: view.reopen_finance_compliance_deadline_path(deadline),
                not_applicable: view.close_finance_compliance_deadline_path(deadline, status: "not_applicable"),
                payables: view.finance_payables_path }
      }
    end

    private

    def today = Date.current

    def groups(entity)
      scope = ComplianceDeadline.includes(:purchase_invoice, :done_by_user, compliance_obligation: :legal_entity).ordered
      scope = scope.for_entity(entity.id) if entity
      late, ahead = scope.outstanding.to_a.partition { |deadline| deadline.due_on < today }
      soon, later = ahead.partition { |deadline| deadline.due_on <= today + Finance::ComplianceDeadlinesController::SOON_DAYS }

      [group("late", "En retard", late), group("soon", "Dans les 30 jours", soon), group("later", "Plus tard", later),
       group("recent", "Fait récemment", recent(scope))]
    end

    def recent(scope)
      day = ->(deadline) { deadline.effective_done_on || deadline.due_on }
      scope.where(due_on: (today - 1.year)..).select(&:closed?).select { |deadline| day.call(deadline) >= today - RECENT_DAYS }
           .sort_by(&day).reverse
    end

    def group(key, title, deadlines) = { key: key, title: title, rows: deadlines.map { |deadline| row(deadline) } }

    # Une échéance de paiement ne se coche pas : elle se solde par sa facture.
    def row(deadline)
      waiting_invoice = deadline.open? && deadline.payment? && deadline.purchase_invoice.nil?
      markable = deadline.open? && !deadline.payment?
      {
        id: deadline.id, title: deadline.display_title, entity: deadline.legal_entity.name, date: long_date(deadline.due_on),
        late: deadline.overdue?, open: deadline.open?, timing: timing(deadline), payment: payment_label(deadline),
        status: { kind: STATUS_KINDS.fetch(deadline.effective_status), label: deadline.status_label },
        url: view.finance_compliance_deadline_path(deadline),
        encode_url: (view.new_finance_purchase_invoice_path(compliance_deadline_id: deadline.id) if waiting_invoice),
        start_url: (view.start_finance_compliance_deadline_path(deadline) if deadline.purchase_invoice.nil? && deadline.status == "todo"),
        done_url: (view.close_finance_compliance_deadline_path(deadline, status: "done") if markable)
      }
    end

    def timing(deadline)
      if deadline.closed?
        return unless deadline.effective_done_on

        return ["le #{long_date(deadline.effective_done_on)}", deadline.done_by_user && "par #{deadline.done_by_user.display_name}"].compact.join(" ")
      end

      days = deadline.days_left
      return "en retard de #{-days} j" if days.negative?

      days.zero? ? "aujourd’hui" : "dans #{days} j"
    end

    def payment_label(deadline)
      return unless deadline.payment?
      return "Facture à encoder" if deadline.purchase_invoice.nil?

      deadline.settled_by_invoice? ? "Facture payée" : "Dans « À payer »"
    end

    def proof(deadline)
      return unless deadline.proof.attached?

      { name: deadline.proof.filename.to_s, url: view.rails_blob_path(deadline.proof, disposition: "attachment") }
    end

    def invoice_props(invoice)
      return if invoice.nil?

      detail = if invoice.paid? && invoice.paid_on then " le #{long_date(invoice.paid_on)}"
               elsif invoice.due_on then " · échéance le #{long_date(invoice.due_on)}"
               end
      { supplier: invoice.third_party.name, total_cents: invoice.total_cents, paid: invoice.paid?,
        status: "Facture #{invoice.status_label.downcase}#{detail}", url: view.finance_purchase_invoice_path(invoice) }
    end

    # Les factures qu'on peut lier : celles de la même structure, récentes, pas
    # déjà prises par une autre échéance. Payées comprises : un précompte réglé
    # avant d'avoir été rattaché doit pouvoir clore son échéance après coup.
    def candidate_invoices(deadline)
      return [] unless deadline.payment? && deadline.purchase_invoice.nil?

      taken = ComplianceDeadline.where.not(id: deadline.id).where.not(purchase_invoice_id: nil).select(:purchase_invoice_id)
      PurchaseInvoice.where(legal_entity_id: deadline.legal_entity.id).where(issued_on: (deadline.due_on - 1.year)..)
                     .where.not(id: taken).includes(:third_party).order(issued_on: :desc).limit(INVOICES_SHOWN).map do |invoice|
        amount = view.number_to_currency(invoice.total_cents / 100.0)
        { value: invoice.id.to_s,
          label: "#{long_date(invoice.issued_on)} · #{invoice.third_party.name} · #{amount} (#{invoice.status_label.downcase})" }
      end
    end
  end
end
