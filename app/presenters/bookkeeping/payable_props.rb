module Bookkeeping
  # La file « À payer » : ce qu'il y a à virer, à qui, sur quel compte, avec
  # quelle communication. Un payable SANS IBAN reste dans la liste, marqué :
  # faire disparaître une dette parce qu'il manque une coordonnée est la
  # meilleure façon de ne jamais la payer.
  class PayableProps < BaseProps
    def initialize(view:, queue:, entity:)
      super(view: view)
      @queue = queue
      @entity = entity
    end

    def index
      {
        entity_name: entity&.name,
        totals: totals,
        rows: rows.map { |row| payable(row) },
        sepa: sepa,
        expected: queue.expected_payments.map { |deadline| expected(deadline) },
        not_ready: not_ready,
        unencoded: unencoded,
        urls: { purchases: view.finance_purchase_invoices_path, unallocated: view.finance_unallocated_cash_entries_path,
                inbox: view.finance_mail_messages_path, cash_accounts: view.finance_cash_accounts_path }
      }
    end

    # Une clé par dette, « Classe:id » : la file mélange factures, notes de
    # frais, relevés… dont les ids se recoupent.
    def self.sepa_key(row) = "#{row.class.name}:#{row.id}"

    private

    attr_reader :queue, :entity

    def rows = queue.rows

    def totals
      overdue = rows.select(&:payable_overdue?)
      { cents: rows.sum(&:payable_amount_cents), count: rows.size,
        overdue_cents: overdue.sum(&:payable_amount_cents), overdue_count: overdue.size,
        without_iban: rows.count { |row| !row.payable_ready? } }
    end

    def payable(row)
      {
        key: self.class.sepa_key(row), beneficiary: row.payable_beneficiary, label: row.payable_label, url: row.payable_path,
        # Sans filtre, chaque ligne dit quelle structure paie : c'est elle qui
        # choisit le compte en banque d'où part le virement.
        entity: (row.payable_legal_entity&.name if entity.nil?),
        due: long_date(row.payable_due_on), days_late: row.payable_days_late,
        amount_cents: row.payable_amount_cents, remaining_cents: row.remaining_cents,
        allocated_cents: (row.allocated_cents if row.partially_paid?),
        iban: row.payable_iban.presence, communication: row.payable_communication.presence,
        problem: (Finance::SepaCreditTransfer.problem_for(row) if sepa_accounts.any?),
        notes: row.is_a?(PurchaseInvoice) ? invoice_notes(row) : []
      }
    end

    # Ce qu'il faut savoir AVANT de payer une facture : domiciliée, déjà payée
    # par une sortie passée au 440000 sans elle, encodée deux fois (Michael,
    # 2026-11-05, VOO), attendue par l'échéancier.
    def invoice_notes(invoice)
      payment = orphan_payments[invoice.id]&.first
      duplicate = invoice.probable_duplicates.first
      [
        ({ tone: "teal", label: "domiciliation#{" le #{long_date(invoice.settled_on)}" if invoice.settled_on}" } if invoice.direct_debit?),
        ({ tone: "green", label: "déjà payée ? ligne du #{long_date(payment.cash_entry.entry_date)}", title: "#{payment.reason} : à relier depuis la fiche de la facture", url: invoice.payable_path } if payment),
        ({ tone: "yellow", label: "doublon probable de ##{duplicate.id}", url: invoice.payable_path } if duplicate),
        *invoice.compliance_deadlines.map do |deadline|
          { tone: "blue", label: "échéancier : #{deadline.display_title}", url: view.finance_compliance_deadline_path(deadline) }
        end
      ].compact
    end

    def orphan_payments
      @orphan_payments ||= Finance::OrphanSupplierPayments.new(invoices: rows.grep(PurchaseInvoice)).by_invoice
    end

    # Le fichier de virements : une structure par fichier, donc rien tant
    # qu'aucune n'est choisie, et rien sans compte bancaire avec un IBAN.
    def sepa
      return if sepa_accounts.empty?

      { url: view.finance_payables_sepa_path, entity_id: entity.id, today: Date.current.iso8601,
        accounts: sepa_accounts.map { |account| { value: account.id.to_s, label: "#{account.name} · #{CashAccount.format_iban(account.iban)}" } } }
    end

    def sepa_accounts = @sepa_accounts ||= entity ? Finance::SepaCreditTransfer.debtor_accounts(entity).to_a : []

    # Les paiements de l'échéancier dont la pièce n'est pas encore encodée.
    def expected(deadline)
      { id: deadline.id, title: deadline.display_title, entity: deadline.legal_entity.name, due: long_date(deadline.due_on),
        days_late: deadline.overdue? ? -deadline.days_left : 0,
        urls: { show: view.finance_compliance_deadline_path(deadline), encode: view.new_finance_purchase_invoice_path(compliance_deadline_id: deadline.id) } }
    end

    # Les factures reçues qui ne sont pas encore « à payer » (à traiter, à
    # valider), Michael 2026-10-30 : hors file et hors total — sans ventilation
    # ni validation il n'y a pas d'écriture — mais visibles ici, parce que leur
    # échéance court quand même.
    def not_ready
      scope = PurchaseInvoice.where(status: %w[to_process to_validate]).includes(:third_party, :legal_entity)
      scope = scope.where(legal_entity_id: entity.id) if entity
      invoices = scope.sort_by { |invoice| [invoice.due_on || Date.new(9999, 1, 1), invoice.id] }
      { cents: invoices.sum(&:total_cents), rows: invoices.map { |invoice| waiting_invoice(invoice) } }
    end

    def waiting_invoice(invoice)
      { id: invoice.id, name: invoice.third_party&.name || "Facture ##{invoice.id}", status: invoice.status_label, number: invoice.number.presence,
        entity: (invoice.legal_entity&.name if entity.nil?), due: long_date(invoice.due_on), days_late: invoice.days_overdue,
        amount_cents: invoice.total_cents, received: nil, url: view.finance_purchase_invoice_path(invoice), encode_url: nil }
    end

    # Reçues sur compta@ et restées dans la boîte de réception (Michael,
    # 2026-10-30) : hors total elles aussi, mais plus jamais invisibles.
    def unencoded
      mails = Finance::UnencodedMailInvoices.new(legal_entity: entity)
      { cents: mails.total_cents, rows: mails.pieces.map { |piece| waiting_piece(piece) } }
    end

    def waiting_piece(piece)
      { id: piece.attachment.id, name: piece.supplier_name, status: ("Note de crédit, à déduire" if piece.credit_note?), number: piece.number,
        entity: (piece.legal_entity&.name if entity.nil?), due: long_date(piece.due_on),
        days_late: piece.overdue? ? (Date.current - piece.due_on).to_i : 0, amount_cents: piece.signed_cents,
        received: long_date(piece.mail_message.received_at.to_date), url: view.finance_mail_message_path(piece.mail_message),
        encode_url: view.new_finance_purchase_invoice_path(mail_attachment_id: piece.attachment.id) }
    end
  end
end
