# La note du jour pour la personne qui veille, écrite depuis la fiche du jour.
# Une seule par jour ; vidée, elle s'efface.
class WatchmanNotesController < InertiaController
  def create
    save WatchmanNote.find_or_initialize_by(date: Date.iso8601(watchman_note_params[:date]))
  end

  def update
    save WatchmanNote.find(params[:id])
  end

  private

  def save(note)
    text = watchman_note_params[:note].to_s
    if ActionText::Content.new(text).then { |content| content.to_plain_text.blank? && content.attachables.empty? }
      note.destroy if note.persisted?
      return redirect_to(day_path(note), notice: "Pas de note pour ce jour.")
    end

    note.update!(note: text)
    redirect_to day_path(note), notice: "Note enregistrée."
  end

  def day_path(note) = day_details_path(date: note.date.iso8601)

  def watchman_note_params = params.require(:watchman_note).permit(:date, :note)
end
