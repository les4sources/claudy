# La réponse d'un geste fait depuis la fiche séjour (React, page ou panneau) :
# la fiche entière à jour et le message, en JSON (`useSheet`,
# app/frontend/components/stays/sheet.ts). Hors de la fiche, on redirige vers
# elle comme avant.
module StaySheetResponse
  extend ActiveSupport::Concern

  private

  # `BaseController#render` prépare le menu : la réponse n'en montre aucun.
  def set_presenters; end

  def stay_sheet(stay) = Stays::SheetProps.new(stay: stay, view: helpers, user: current_user).to_h

  # Les mêmes clés que dans une page Inertia : snake_case ici, camelCase là-bas.
  def camelize_props(props) = InertiaRails.configuration.prop_transformer(props: props)

  def respond_with_sheet(stay, notice: nil, alert: nil, status: nil, fallback: nil)
    respond_to do |format|
      format.html { redirect_to fallback || stay_path(stay), notice: notice, alert: alert }
      format.json { render_sheet(stay, notice: notice, alert: alert, status: status) }
    end
  end

  # Un porteur d'activité agit sur SES réservations, mais la fiche (montants,
  # coordonnées) ne lui est pas ouverte : il reçoit le message, pas la fiche.
  def render_sheet(stay, notice: nil, alert: nil, status: nil)
    open = !current_user.restricted_to_experiences? && current_user.can_read?(:full)
    render json: { sheet: (camelize_props(stay_sheet(stay)) if open), notice: notice, alert: alert },
           status: status || (alert ? :unprocessable_entity : :ok)
  end
end
