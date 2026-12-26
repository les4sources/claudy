# Gestion des paiements d'un séjour DEPUIS sa modale (calendrier / fiche client).
# La secrétaire vérifie les encaissements sur le compte bancaire ; elle doit
# pouvoir, sans quitter la modale :
#   * AJOUTER un paiement (montant, moyen, statut) au séjour (`create`) ;
#   * BASCULER le statut d'un paiement existant, typiquement pending → paid,
#     directement dans la liste (`update`) ;
#   * SUPPRIMER un paiement encodé par erreur (`destroy`, après confirmation
#     dans le navigateur). Suppression douce : PaperTrail garde la trace.
#
# Après CHAQUE mutation, on recalcule le statut de paiement du séjour
# (`Stay#set_payment_status`, adossé à l'EXIGIBLE) : dès que l'encaissé couvre le
# solde, le séjour bascule en « paid ». La fiche entière revient à jour
# (`StaySheetResponse`).
#
# Sécurité : le paiement est TOUJOURS chargé via `Payment.where(stay_id: @stay.id)`
# — seuls les paiements DIRECTEMENT rattachés au séjour sont éditables ici. Les
# paiements du canal booking historique (sans `stay_id`) restent gérés par leur
# propre écran ; on ne les mute jamais depuis la modale séjour.
class StayPaymentsController < BaseController
  include StaySheetResponse

  before_action :set_stay

  def create
    @payment = Payment.new(create_params.merge(stay: @stay))

    if @payment.save
      @stay.set_payment_status
      respond_with_sheet @stay, notice: "Paiement ajouté au séjour."
    else
      respond_with_sheet @stay, alert: @payment.errors.full_messages.to_sentence.presence || "Ajout du paiement impossible."
    end
  end

  def update
    @payment = @stay.direct_payments.find(params[:id])
    return refuser_paiement_bancaire if @payment.bank_linked?

    if @payment.update(update_params)
      @stay.set_payment_status
      respond_with_sheet @stay, notice: "Paiement mis à jour."
    else
      respond_with_sheet @stay, alert: @payment.errors.full_messages.to_sentence.presence || "Mise à jour du paiement impossible."
    end
  end

  def destroy
    @payment = @stay.direct_payments.find(params[:id])

    return refuser_paiement_bancaire if @payment.bank_linked?

    unless @payment.deletable_from_stay?
      return respond_with_sheet @stay, alert: "Ce paiement ne se supprime pas d'ici (Pizza Party ou paiement Stripe)."
    end

    @payment.soft_delete!(validate: false)
    @stay.set_payment_status
    respond_with_sheet @stay, notice: "Paiement supprimé."
  end

  private

  # Un paiement relié à une ligne de banque se gère depuis la ligne (Michael,
  # 2026-10-22) : le modifier ici le ferait diverger de l'argent reçu, et la
  # prochaine affectation le remettrait d'aplomb sans prévenir.
  def refuser_paiement_bancaire
    respond_with_sheet @stay, alert: "Ce paiement vient de la ligne de banque ##{@payment.cash_entry_id} : " \
                                     "retire ou corrige l'affectation de la ligne, le paiement suivra."
  end

  def set_stay
    @stay = Stay.find(params[:stay_id])
  end

  # `paid_on` (date d'encaissement réelle) est optionnel : un champ date laissé
  # vide arrive en chaîne vide, qu'ActiveRecord caste en nil — le paiement
  # retombe alors sur sa date de saisie (cf. `Payment#effective_date`).
  def create_params
    params.require(:payment).permit(:amount, :payment_method, :status, :paid_on)
  end

  def update_params
    params.require(:payment).permit(:amount, :payment_method, :status, :paid_on)
  end

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "accounting",
      active_secondary: "payments"
    )
    @home_view = true
  end
end
