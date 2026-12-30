module SalesInvoices
  # Rattacher une réservation de plus à une facture déjà au registre (Michael,
  # 2026-12-30 : une facture OkiOki pour deux séjours). La facture ne bouge
  # pas ; la réservation, elle, sort de la file Facturation comme si on venait
  # d'enregistrer sa facture (`Register`).
  #
  # Seule la facture d'une réservation (`on_payment`) en prend d'autres : celle
  # qui a son écriture au journal Ventes a déjà reconnu sa recette, et le séjour
  # la compterait une seconde fois à son encaissement.
  class AttachSource < ServiceBase
    class Refused < StandardError; end

    def self.accepting = SalesInvoice.invoices.where(posting_mode: "on_payment")

    def initialize(sales_invoice:, source:, whodunnit: nil)
      @invoice = sales_invoice
      @source = source
      @whodunnit = whodunnit
    end

    def run = catch_error(context: { sales_invoice: @invoice&.id, source: "#{@source.class}##{@source&.id}" }) { attach }
    def run! = attach

    private

    def attach
      unless @invoice.on_payment? && !@invoice.credit_note?
        raise Refused, "#{@invoice.label} n'est pas la facture d'une réservation : elle ne peut pas en facturer une."
      end

      linked = SalesInvoiceSource.find_by(source_type: @source.class.name, source_id: @source.id)
      raise Refused, "Cette réservation est déjà rattachée à #{linked.sales_invoice&.label || 'une facture'}." if linked

      PaperTrail.request(whodunnit: @whodunnit || "sales_invoice") do
        ApplicationRecord.transaction do
          @invoice.sales_invoice_sources.create!(source: @source)
          @source.update!(invoice_status: Invoicing::Queue::SENT)
        end
      end

      @invoice
    end
  end
end
