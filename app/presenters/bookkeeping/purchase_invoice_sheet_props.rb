module Bookkeeping
  # LA FICHE d'une facture d'achat : où elle en est, ce qui a été payé, et les
  # gestes que son statut permet. `editor` = la personne écrit en Comptabilité ;
  # un membre du pôle, lui, ne fait que valider ou contester.
  class PurchaseInvoiceSheetProps < BaseProps
    VERSIONS_SHOWN = 20
    LINES_SHOWN = 20
    VERSION_LABELS = { "create" => "Encodée", "update" => "Modifiée", "destroy" => "Supprimée" }.freeze

    def initialize(view:, invoice:, user:)
      super(view: view)
      @invoice = invoice
      @user = user
    end

    def to_h
      return reading if view.entity_reading?

      {
        invoice: summary, alerts: alerts, balance: balance, lines: lines, journal_entry: journal_entry,
        document: PurchaseInvoiceProps.new(view: view).document(invoice),
        bank: bank, orphan_payments: orphan_payments, transfer: transfer, member: member, settling_reports: settling_reports,
        unpost: unpost, versions: versions, editor: editor?, urls: urls
      }
    end

    private

    attr_reader :invoice, :user

    # Pour qui ne lit que la comptabilité d'une structure : la facture, sa pièce
    # et son écriture. Ni les notes de l'équipe, ni les membres, ni les lignes de
    # banque à rapprocher, ni les gestes.
    def reading
      {
        invoice: summary.merge(notes: nil), alerts: alerts, balance: balance, lines: lines, journal_entry: journal_entry,
        document: PurchaseInvoiceProps.new(view: view).document(invoice), bank: nil, orphan_payments: [], transfer: nil, member: nil,
        settling_reports: [], unpost: nil, versions: [], editor: false, reader: true, urls: { index: view.finance_purchase_invoices_path }
      }
    end

    def editor? = user.can_write?(:accounting)

    def summary
      {
        id: invoice.id, title: [("Note de crédit" if invoice.credit_note?), invoice.reference.presence || "Facture ##{invoice.id}"].compact.join(" · "),
        stage: invoice.status, status: PurchaseInvoiceProps.status(invoice), credit_note: invoice.credit_note?,
        total_cents: invoice.signed_total_cents, supplier: invoice.third_party.name, number: invoice.number.presence, entity: invoice.legal_entity.name,
        issued_on: long_date(invoice.issued_on), due_on: long_date(invoice.due_on), payment_reference: invoice.payment_reference.presence,
        settled: settled, notes: invoice.notes.presence, frozen: invoice.frozen_content?, editable: !invoice.locked_for_edit?,
        validation_team: (invoice.validation_team&.name || "concerné" if invoice.requires_validation?), can_validate: invoice.to_validate? && invoice.validatable_by?(user),
        paid_on: long_date(invoice.paid_on), remaining_cents: invoice.remaining_cents,
        credited_invoice: (related(invoice.credited_invoice) if invoice.credited_invoice), credit_notes: invoice.credit_notes.map { |note| related(note) }
      }
    end

    def related(other)
      { id: other.id, name: other.number.presence || "##{other.id}", date: long_date(other.issued_on), cents: other.signed_total_cents,
        status: other.status_label.downcase, url: view.finance_purchase_invoice_path(other) }
    end

    # Déclarée réglée : par où, et si sa ligne ou son écriture est attendue.
    def settled
      return if invoice.credit_note? || !invoice.settled_beforehand?

      { via: invoice.settled_via, label: invoice.settlement_label, on: long_date(invoice.settled_on) }
    end

    def alerts
      duplicates = invoice.probable_duplicates.includes(:third_party).map do |other|
        { **related(other), number: other.number.presence, reason: invoice.duplicate_reason(other) }
      end
      {
        double_signature_cents: (PurchaseInvoice::DOUBLE_SIGNATURE_CENTS if invoice.double_signature?),
        disputed: ({ reason: invoice.dispute_reason, by: invoice.validated_by&.display_name } if invoice.disputed?),
        validated: (validated if invoice.validated_at.present?), missing_vat: invoice.quality_flags.include?("no_vat_number"), duplicates: duplicates
      }
    end

    def validated = { by: invoice.validated_by&.display_name, at: I18n.l(invoice.validated_at, format: "%-d %B %Y à %Hh%M") }

    def balance
      return unless invoice.to_pay? || invoice.paid?

      { allocated_cents: invoice.allocated_cents, remaining_cents: invoice.remaining_cents,
        credited_cents: invoice.credit_note? ? 0 : invoice.credited_cents,
        imputed_cents: (invoice.imputed_cents if invoice.credit_note? && invoice.credited_invoice) }
    end

    def lines
      { rows: invoice.purchase_invoice_lines.includes(:general_account, :team).map { |line| line_props(line) },
        cents: invoice.lines_total_cents, missing_cents: invoice.total_cents - invoice.lines_total_cents }
    end

    def line_props(line)
      { id: line.id, account: line.general_account.to_s, label: line.label.presence, team: line.team&.name, amount_cents: line.amount_cents,
        net_cents: line.net_amount_cents, vat_rate: (line.vat_rate if line.vat_cents.nonzero?) }
    end

    def journal_entry
      entry = JournalEntry.find_by(source: invoice, journal: "purchases")
      entry && { reference: entry.reference, date: long_date(entry.entry_date), url: view.finance_journal_entry_path(entry),
                 posted_on: long_date(invoice.posted_at&.to_date) }
    end

    # Déjà réglée par la banque, ou domiciliée : la ligne du relevé est peut-être
    # déjà là.
    def bank
      return unless invoice.to_pay? && invoice.expects_bank_line?

      PurchaseInvoices::BankLineCandidates.new(invoice).entries.includes(:cash_account).map do |entry|
        { **cash_line(entry), id: entry.id, detail: "#{entry.cash_account.name}, encore à affecter" }
      end
    end

    # Déjà payée par une ligne passée au 440000 sans la facture (Michael,
    # 2026-11-05, VOO) : on relie, on ne repaie pas.
    def orphan_payments
      return [] unless invoice.to_pay?

      Array(Finance::OrphanSupplierPayments.new(invoices: [invoice]).for(invoice)).map do |candidate|
        { **cash_line(candidate.cash_entry), id: candidate.allocation.id, detail: "#{candidate.reason} (#{candidate.confidence} %)" }
      end
    end

    def cash_line(entry)
      { title: "Ligne ##{entry.id} du #{long_date(entry.entry_date)}", url: view.finance_cash_entry_path(entry), amount_cents: entry.amount_cents,
        counterparty: entry.counterparty_name.presence || entry.label }
    end

    # Ce qu'il faut pour payer : l'IBAN et la communication à copier, et les
    # caisses de la structure. Plusieurs caisses, c'est à l'humain de dire de
    # laquelle l'argent sort.
    def transfer
      return unless invoice.to_pay? && !invoice.credit_note? && !invoice.expects_bank_line? && !invoice.awaiting_offset_entry?

      cash_accounts = CashAccount.actives.where(kind: "cash", legal_entity_id: invoice.legal_entity_id).ordered
      { iban: invoice.payable_iban.presence, communication: invoice.payable_communication, cash_accounts: records(cash_accounts),
        supplier_url: view.edit_finance_third_party_path(invoice.third_party), due_on: field(invoice.due_on) }
    end

    # « Payée par un membre » : qui a payé, ou la dépense du même montant qu'il a
    # déjà déclarée sur sa note.
    def member
      return if invoice.credit_note? || PurchaseInvoices::PaidByMember::OPEN_STATUSES.exclude?(invoice.status)

      { humans: records(Human.ordered_all),
        lines: PurchaseInvoices::PaidByMember.candidate_lines(invoice).limit(LINES_SHOWN).map { |line| { value: line.id.to_s, label: expense_label(line) } } }
    end

    def expense_label(line)
      report = line.expense_report
      [report.reference.presence || "Note ##{report.id}", report.human&.name, long_date(line.spent_on), line.label].join(" · ")
    end

    def settling_reports
      return [] unless invoice.member_paid?

      invoice.settling_expense_reports.includes(:human).map do |report|
        { id: report.id, human: report.human&.name, title: report.decorate.title, status: report.status_label.downcase, url: view.finance_expense_report_path(report) }
      end
    end

    def unpost
      return unless invoice.to_pay?

      { refusal: PurchaseInvoices::Unpost.refusal_for(invoice) }
    end

    def versions
      invoice.versions.reorder(created_at: :desc).limit(VERSIONS_SHOWN).map do |version|
        status = version.changeset["status"]&.last
        { id: version.id, label: VERSION_LABELS.fetch(version.event, version.event), at: long_date(version.created_at.to_date),
          author: author(version.whodunnit), status: (PurchaseInvoice::STATUS_LABELS[status] || status if status) }
      end
    end

    # Un geste automatique est signé d'un nom technique (« purchase_invoices ») : rien à lire là.
    def author(whodunnit) = (whodunnit if whodunnit.to_s.match?(/[@: ]/))

    def urls
      member_actions = %i[submit dispute reopen validate_by_team pay_in_cash paid_by_member unpost link_payment record_bank_payment unsettle
                          declare_settlement replace_document].index_with { |action| view.public_send("#{action}_finance_purchase_invoice_path", invoice) }
      member_actions.merge(
        index: view.finance_purchase_invoices_path, edit: view.edit_finance_purchase_invoice_path(invoice),
        recurring: (view.new_finance_recurring_expense_path(recurring_expense: RecurringExpense.prefill_from(invoice)) unless invoice.credit_note?)
      )
    end
  end
end
