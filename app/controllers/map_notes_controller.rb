# Les notes datées d'une plante, sur sa fiche (epic #348, phase 7) : « 12 mars
# — bourgeons gelés ». Ajout inline, suppression (soft-delete) ; chaque geste
# rend la fiche à jour ; l'écran garde la saisie en cours dans le dossier.
#
# Le porteur vient TOUJOURS de la route (`/map/plants/:plant_id/notes`) : le
# type polymorphe n'est jamais lu dans les paramètres.
class MapNotesController < InertiaController
  include MapSheetResponse

  access_section :map
  before_action :get_plant

  def create
    @note = @plant.map_notes.new(author: current_user)
    @note.assign_attributes(note_params)
    @note.noted_on ||= Date.current
    return refuse_sheet(refusal) unless @note.save

    render_sheet(@plant.reload)
  end

  # La note d'une autre plante, ou déjà supprimée, n'existe pas ici : 404.
  def destroy
    @plant.map_notes.find(params[:id]).soft_delete!(validate: false)
    render_sheet(@plant.reload)
  end

  private

  def get_plant
    @plant = Plant.find(params[:plant_id])
  end

  def note_params
    params.require(:map_note).permit(:body, :noted_on)
  end

  def refusal
    @note.errors.map do |error|
      { body: "La note est vide : écris ce que tu as observé.", noted_on: "La date de la note est illisible." }
        .fetch(error.attribute, error.full_message)
    end
  end
end
