# Le calendrier de récolte d'une plante, sur sa fiche (epic #348, phase 7).
#
# Tant que la plante n'a pas de fenêtre propre, elle HÉRITE de celles de son
# espèce (`Plant#harvest_windows_effective`). « Personnaliser » copie toutes les
# fenêtres de l'espèce sur la plante ; l'édition remplace ensuite l'ENSEMBLE de
# ses fenêtres d'un coup ; « Revenir au calendrier de l'espèce » les supprime.
#
# Chaque geste rend la fiche à jour ; l'écran garde la saisie en cours dans le
# dossier de la plante.
class PlantHarvestsController < InertiaController
  include MapSheetResponse

  access_section :map
  before_action :get_plant

  # POST /map/plants/:plant_id/harvest/customize
  def customize
    if @plant.harvest_windows.empty? && @plant.plant_species
      PlantHarvestWindow.transaction do
        @plant.plant_species.harvest_windows.each do |window|
          @plant.harvest_windows.create!(part: window.part, months: window.months)
        end
      end
    end
    render_sheet(@plant.reload)
  end

  # PATCH /map/plants/:plant_id/harvest — `harvest[parts][fruit][]=9`… Les
  # parties absentes des paramètres sont supprimées ; une partie présente sans
  # mois est refusée (422), pour ne pas effacer une récolte par mégarde.
  def update
    parts = PlantHarvestWindow.parts_from_params(params.fetch(:harvest, {}).fetch(:parts, {}))
    _draft, errors = PlantHarvestWindow.replace_for(@plant, parts)
    return refuse_sheet(errors) if errors.any?

    render_sheet(@plant.reload)
  end

  # DELETE /map/plants/:plant_id/harvest
  def destroy
    @plant.harvest_windows.destroy_all
    render_sheet(@plant.reload)
  end

  private

  def get_plant
    @plant = Plant.includes(:harvest_windows, plant_species: :harvest_windows).find(params[:plant_id])
  end
end
