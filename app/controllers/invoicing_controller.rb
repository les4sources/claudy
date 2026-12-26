# Poste de travail FACTURATION du Pôle Admin (Michael 2026-07-26).
#
# Remplace « Comptabilité / Tableau de bord », qui empilait quatre tableaux
# quasi identiques (hébergements / espaces × montant à définir / facture à
# fournir). Ici, une seule file de travail normalisée par `Invoicing::Queue`,
# et une action pour marquer une facture envoyée sans quitter la page.
class InvoicingController < InertiaController
  # Historique des envois par année (Michael 2026-09-06) : `?year=` choisit
  # l'année, une valeur inconnue retombe sur la plus récente.
  def index
    render inertia: Invoicing::PageProps.new(view: helpers).index(year: params[:year])
  end

  # Bascule du statut de facture d'un réservable (« à fournir » ↔ « envoyée »).
  # La cible est POLYMORPHE : `kind` dit sur quel modèle taper, et n'accepte que
  # les clés connues de la file — un `params` fantaisiste lève plutôt que de
  # laisser passer un `constantize` arbitraire.
  def update_status
    model  = Invoicing::Queue.model_for(params[:kind])
    record = model.find(params[:id])
    status = params[:invoice_status].presence_in([Invoicing::Queue::REQUESTED,
                                                  Invoicing::Queue::SENT, ""])

    if status.nil?
      return redirect_to invoicing_path, alert: "Statut de facture invalide."
    end

    record.update(invoice_status: status)
    # `year` : on reste sur l'année d'envois qu'on regardait.
    redirect_to invoicing_path(year: params[:year].presence), notice: notice_for(status)
  rescue KeyError
    redirect_to invoicing_path, alert: "Type de réservation inconnu."
  end

  private

  def notice_for(status)
    case status
    when Invoicing::Queue::SENT      then "Facture marquée comme envoyée."
    when Invoicing::Queue::REQUESTED then "Facture remise dans la file « à fournir »."
    else "Facture marquée comme non requise."
    end
  end
end
