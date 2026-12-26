# Notes de réunion d'un point de l'ODJ, écrites sur la page du rassemblement. Une
# note par (point, rassemblement) : on écrit toujours celle du rassemblement
# courant, les précédentes restent en lecture seule.
class AgendaItemNotesController < BaseController
  def update
    gathering = Gathering.find(params[:gathering_id])
    note = gathering.agenda_items.find(params[:agenda_item_id]).notes.find_or_initialize_by(gathering: gathering)
    note.body = params.dig(:agenda_item_note, :body)

    if store(note)
      redirect_to gathering_path(gathering), notice: "Notes enregistrées."
    else
      redirect_to gathering_path(gathering), alert: "Les notes n'ont pas pu être enregistrées."
    end
  end

  private

  # Vider les notes supprime l'enregistrement : le point redevient « sans notes ».
  def store(note)
    return note.save if note.body.to_plain_text.present?

    note.persisted? ? note.destroy.destroyed? : true
  end
end
