module Finance
  # Une facture, plusieurs réservations (Michael, 2026-12-30) : rattacher une
  # réservation de la file Facturation à une facture déjà enregistrée, ou
  # défaire ce lien. On finit sur la fiche de la facture.
  class SalesInvoiceSourcesController < ::InertiaController
    include AccountingReactScreen

    # `source` = la clé d'une ligne de la file (« stay-1923 »).
    def create
      invoice = SalesInvoice.find_by(id: params[:sales_invoice_id])
      return redirect_back_or_to(invoicing_path, alert: "Choisis une facture.") unless invoice

      kind, _, id = params[:source].to_s.rpartition("-")
      source = Invoicing::Queue.model_for(kind).find(id)
      SalesInvoices::AttachSource.new(sales_invoice: invoice, source: source, whodunnit: current_user&.email).run!

      redirect_to finance_sales_invoice_path(invoice), notice: "Réservation rattachée à #{invoice.label} : elle sort de la file."
    rescue KeyError, ActiveRecord::RecordNotFound
      redirect_back_or_to invoicing_path, alert: "Réservation introuvable."
    rescue SalesInvoices::AttachSource::Refused, ActiveRecord::RecordInvalid => e
      redirect_back_or_to invoicing_path, alert: e.message
    end

    def destroy
      link = SalesInvoiceSource.find(params[:id])
      SalesInvoices::DetachSource.new(link: link, whodunnit: current_user&.email).run!
      redirect_to finance_sales_invoice_path(link.sales_invoice), notice: "Réservation détachée : elle retourne dans la file Facturation."
    rescue SalesInvoices::DetachSource::Refused, ActiveRecord::RecordInvalid => e
      redirect_to finance_sales_invoice_path(link.sales_invoice), alert: e.message
    end
  end
end
