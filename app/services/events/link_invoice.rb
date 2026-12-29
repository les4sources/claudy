module Events
  # « Déjà facturé » pour la part d'un organisateur (Michael, 2026-12-29), comme
  # `CarrierStatements::LinkInvoice` pour un relevé : la société qui paie la
  # personne nous a envoyé sa facture, qui porte la charge et la dette.
  #
  # Le règlement a passé UNE écriture pour toutes les parts : on ne la touche
  # pas. Une seconde écriture, dont la source est la part, reprend ce seul
  # montant. `UnlinkInvoice` fait l'inverse.
  class LinkInvoice < ServiceBase
    class Refused < StandardError; end

    EXCLUDED_STATUSES = CarrierStatements::LinkInvoice::EXCLUDED_STATUSES

    # Les factures du tiers payé où il reste de la place pour cette part.
    def self.candidates(line)
      return [] if line.third_party.nil?

      PurchaseInvoice.invoices.where(third_party: line.third_party).where.not(status: EXCLUDED_STATUSES)
                     .where(total_cents: line.amount_cents..).ordered
                     .select { |invoice| invoice.fees_room_cents >= line.amount_cents }
    end

    # Ce qui empêche de passer une écriture sur cette part aujourd'hui, ou nil.
    def self.closed_books(entry)
      return "L'exercice #{entry.fiscal_year.label} est clôturé : l'écriture ne se corrige plus." if entry.fiscal_year&.closed?
      return unless MonthClosing.closed?(Date.current)

      "#{I18n.l(Date.current.beginning_of_month, format: '%B %Y')} est arrêté : aucune écriture ne s'y passe plus."
    end

    def initialize(line:, purchase_invoice:, whodunnit: nil)
      @line = line
      @invoice = purchase_invoice
      @whodunnit = whodunnit
    end

    def run = catch_error(context: { event_settlement_line: @line&.id }) { link }
    def run! = link

    private

    def link
      PaperTrail.request(whodunnit: @whodunnit || "event_settlement") do
        ApplicationRecord.transaction do
          @line.lock!
          # Deux parts liées en même temps ne doivent pas dépasser la facture.
          @invoice&.lock!
          guard!
          take_back
          @line.update!(purchase_invoice: @invoice)
          @line.event_settlement.refresh_status!
        end
      end
      @line
    end

    def settlement_entry
      @settlement_entry ||= JournalEntry.find_by(source: @line.event_settlement, journal: "purchases")
    end

    # Les mêmes comptes que le règlement, dans l'autre sens.
    def take_back
      charge = settlement_entry.journal_lines.find { |line| line.debit_cents.to_i.positive? }
      debt = settlement_entry.journal_lines.find { |line| line.credit_cents.to_i.positive? }
      label = "#{@line.payable_label} (compris dans la facture #{@invoice.reference})"

      Accounting::PostDocument.new(
        legal_entity: settlement_entry.legal_entity, journal: "purchases", entry_date: Date.current,
        label: label, source: @line, whodunnit: @whodunnit,
        lines: [
          { account: debt.general_account, third_party: @line.payable_third_party, label: label, debit_cents: @line.amount_cents },
          { account: charge.general_account, team: charge.team, label: label, credit_cents: @line.amount_cents }
        ]
      ).run!
    end

    def guard!
      raise Refused, "Choisis la facture qui comprend cette part." if @invoice.nil?
      raise Refused, "Cette part est déjà comprise dans la facture #{@line.purchase_invoice.reference}." if @line.invoiced?
      raise Refused, "Cette part est nulle : il n'y a rien à facturer." unless @line.amount_cents.positive?
      if @line.cash_allocations.any?
        raise Refused, "Un virement est déjà rapproché de cette part : retire d'abord ce rapprochement."
      end

      guard_invoice!
      raise Refused, "Ce règlement n'a pas d'écriture." if settlement_entry.nil?

      closed = self.class.closed_books(settlement_entry)
      raise Refused, closed if closed
    end

    def guard_invoice!
      raise Refused, "Une note de crédit ne facture rien : choisis une facture." if @invoice.credit_note?
      if EXCLUDED_STATUSES.include?(@invoice.status)
        raise Refused, "La facture #{@invoice.reference} est #{@invoice.status_label.downcase} : elle ne peut pas porter cette part."
      end
      if @line.third_party.nil? || @invoice.third_party_id != @line.third_party_id
        raise Refused, "La facture #{@invoice.reference} ne vient pas de #{@line.payable_beneficiary}, à qui cette part est due."
      end
      return if @invoice.fees_room_cents >= @line.amount_cents

      raise Refused, "La facture #{@invoice.reference} est plus petite que les parts et relevés qu'elle devrait couvrir."
    end
  end
end
