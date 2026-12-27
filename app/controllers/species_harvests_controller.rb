# Le calendrier de récolte PAR DÉFAUT d'une espèce (epic #348, phase 7), sur sa
# fiche. Les plantes sans calendrier propre le suivent. PATCH remplace toutes les
# fenêtres : une partie absente n'est plus récoltée.
class SpeciesHarvestsController < InertiaController
  access_section :map

  def update
    species = PlantSpecies.find(params[:map_espece_id])
    parts = PlantHarvestWindow.parts_from_params(params.fetch(:harvest, {}).fetch(:parts, {}))
    _draft, errors = PlantHarvestWindow.replace_for(species, parts)
    if errors.any?
      redirect_to map_espece_path(species), inertia: { errors: { harvest: errors.join(" ") } }
    else
      redirect_to map_espece_path(species), notice: "Calendrier de récolte enregistré."
    end
  end
end
