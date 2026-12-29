module CarrierStatements
  # « Déjà facturé » (Michael, 2026-12-29, relevé #22 d'Olivier) : les
  # prestations du relevé sont comprises dans une facture que le tiers payé nous
  # a déjà envoyée (la SPRL, 2026-013, qui facture aussi d'autres activités).
  #
  # C'est la FACTURE qui porte la charge et la dette. Le relevé, lui, garde la
  # trace de qui a fait quoi : ni écriture, ni ligne dans « À payer », sans quoi
  # les mêmes heures compteraient deux fois. S'il était déjà émis, son écriture
  # est contre-passée. Aucun email dans les deux cas.
  #
  # Ça se défait : `Reopen` le remet en brouillon et le détache de la facture.
  class LinkInvoice < ServiceBase
    class Refused < StandardError; end

    # Une facture contestée peut disparaître ; payée par un membre, elle n'a
    # jamais été une dette envers ce tiers.
    EXCLUDED_STATUSES = %w[disputed member_paid].freeze

    # Les factures du tiers payé qui peuvent contenir ce relevé.
    def self.candidates(statement)
      payee = statement.third_party || ThirdParty.find_by(human: statement.human)
      return PurchaseInvoice.none if payee.nil?

      PurchaseInvoice.invoices.where(third_party: payee).where.not(status: EXCLUDED_STATUSES)
                     .where(total_cents: statement.total_fee_cents..).ordered
    end

    def initialize(statement:, purchase_invoice:, whodunnit: nil)
      @statement = statement
      @invoice = purchase_invoice
      @whodunnit = whodunnit
    end

    def run = catch_error(context: { carrier_statement: @statement&.id }) { link }
    def run! = link

    # Ce qui empêche de lier, ou nil.
    def refusal
      guard!
      nil
    rescue Refused => e
      e.message
    end

    private

    def link
      PaperTrail.request(whodunnit: @whodunnit || "carrier_statement") do
        ApplicationRecord.transaction do
          @statement.lock!
          # Deux relevés liés en même temps ne doivent pas dépasser la facture.
          @invoice&.lock!
          guard!
          reverse_entry if journal_entry

          @statement.recompute_total
          @statement.update!(status: "invoiced", purchase_invoice: @invoice, posted_at: nil)
        end
      end
      @statement.reload
    end

    def journal_entry
      @journal_entry ||= JournalEntry.find_by(source: @statement, journal: "purchases")
    end

    def reverse_entry
      Accounting::ReverseEntry.new(
        journal_entry: journal_entry, entry_date: Date.current, whodunnit: @whodunnit,
        label: "Contre-passation — #{journal_entry.label} (déjà compris dans la facture #{@invoice.reference})"
      ).run!
      JournalEntry.where(source_type: "CarrierStatement", source_id: @statement.id)
                  .update_all(source_type: nil, source_id: nil)
    end

    def guard!
      raise Refused, "Choisis la facture qui comprend ces prestations." if @invoice.nil?
      unless @statement.draft? || @statement.issued?
        raise Refused, "Ce relevé est #{@statement.status_label.downcase} : il ne se lie plus à une facture."
      end
      raise Refused, "Ce relevé n'a aucune ligne." if @statement.carrier_statement_lines.empty?
      if @statement.cash_allocations.any?
        raise Refused, "Un virement est déjà rapproché de ce relevé : retire d'abord ce rapprochement."
      end

      guard_invoice!
      guard_entry! if journal_entry
    end

    def guard_invoice!
      raise Refused, "Une note de crédit ne facture rien : choisis une facture." if @invoice.credit_note?
      if EXCLUDED_STATUSES.include?(@invoice.status)
        raise Refused, "La facture #{@invoice.reference} est #{@invoice.status_label.downcase} : elle ne peut pas porter ce relevé."
      end
      unless @invoice.third_party_id == payee_id
        raise Refused, "La facture #{@invoice.reference} ne vient pas de #{@statement.payee_name}, à qui ce relevé est adressé."
      end

      linked = CarrierStatement.where(purchase_invoice: @invoice).where.not(id: @statement.id).sum(:total_fee_cents)
      return if linked + @statement.total_fee_cents.to_i <= @invoice.total_cents

      raise Refused, "La facture #{@invoice.reference} est plus petite que les relevés qu'elle devrait couvrir."
    end

    def payee_id = @statement.third_party_id || ThirdParty.find_by(human: @statement.human)&.id

    def guard_entry!
      if journal_entry.fiscal_year&.closed?
        raise Refused, "L'exercice #{journal_entry.fiscal_year.label} est clôturé : l'écriture ne se contre-passe plus."
      end
      return unless MonthClosing.closed?(Date.current)

      raise Refused, "#{I18n.l(Date.current.beginning_of_month, format: '%B %Y')} est arrêté : l'écriture ne s'y contre-passe plus."
    end
  end
end
