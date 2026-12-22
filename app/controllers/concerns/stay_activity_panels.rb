# Réponse Turbo Stream des gestes sur les activités d'un séjour, partagée par
# les réservations (`ExperienceBookingsController`) et les souhaits
# (`StayActivityWishesController`).
module StayActivityPanels
  extend ActiveSupport::Concern

  private

  # Une mutation d'activité change DEUX zones de la fiche séjour : la liste des
  # activités et les montants (total, encaissé, solde). Un simple redirect ne
  # remplace que la frame d'où part la soumission — l'admin voyait donc sa
  # nouvelle activité apparaître au-dessus d'un total resté faux jusqu'au
  # rechargement suivant. On répond en Turbo Stream pour rafraîchir les deux.
  #
  # `notice` / `alert` s'affichent DANS la frame des activités : la modale est un
  # <dialog> en top-layer, un flash du layout resterait sous son voile — et un
  # remplacement à l'identique (même nombre de participants) passait pour un
  # clic sans effet. Turbo applique un flux même en 404/422 : l'échec est donc
  # visible lui aussi, là où `head` laissait l'écran muet.
  def render_stay_panels(stay, notice: nil, alert: nil, status: :ok)
    @stay = stay.reload
    @assignable_availabilities = ExperienceAvailability.assignable_for(current_user, @stay)

    render turbo_stream: [
      turbo_stream.replace("stay_#{@stay.id}_activities") do
        render_to_string(partial: "stays/activities", locals: { notice: notice, alert: alert })
      end,
      turbo_stream.replace("stay_#{@stay.id}_payments") { render_to_string(partial: "stays/payments_panel") }
    ], status: status
  end
end
