module SalesInvoices
  # Défaire un rattachement fait par erreur (`AttachSource`) : la réservation
  # retourne dans la file Facturation, « à fournir ».
  #
  # Refusé pour la dernière réservation d'une facture (elle ne facturerait plus
  # rien : on la retire du registre), et dès qu'un encaissement est rapproché :
  # sa recette est déjà ventilée sur toutes les réservations de la facture.
  class DetachSource < ServiceBase
    class Refused < StandardError; end

    def initialize(link:, whodunnit: nil)
      @link = link
      @invoice = link.sales_invoice
      @whodunnit = whodunnit
    end

    def run = catch_error(context: { sales_invoice_source: @link&.id }) { detach }
    def run! = detach

    def self.allowed?(invoice) = invoice.sales_invoice_sources.size > 1 && invoice.cash_allocations.none?

    private

    def detach
      PaperTrail.request(whodunnit: @whodunnit || "sales_invoice") do
        ApplicationRecord.transaction do
          @invoice.lock!
          if @invoice.cash_allocations.any?
            raise Refused, "Un encaissement est rapproché de cette facture : retire-le avant de détacher une réservation."
          end
          if @invoice.sales_invoice_sources.count < 2
            raise Refused, "C'est la seule réservation de cette facture : retire plutôt la facture du registre."
          end

          @link.destroy!
          @link.source&.update!(invoice_status: Invoicing::Queue::REQUESTED)
        end
      end

      @invoice
    end
  end
end
