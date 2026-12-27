# Les rôles du jour (veille, nourrissage…), depuis la fiche du jour. Un clic sur
# une personne la fait avancer d'un cran : personne, en renfort, au poste, puis
# de nouveau personne.
class HumanRolesController < InertiaController
  # Le planning, c'est la fiche du jour : on la feuillette jour par jour.
  def index = redirect_to(day_details_path(date: Date.current.iso8601))

  def create
    held = HumanRole.find_by(human_role_params)

    if held.nil? then held = HumanRole.create!(human_role_params.merge(status: :backup))
    elsif held.backup? then held.update!(status: :selected)
    else held.destroy
    end
    redirect_to day_details_path(date: held.date.iso8601)
  end

  private

  def human_role_params = params.permit(:human_id, :role_id, :date)
end
