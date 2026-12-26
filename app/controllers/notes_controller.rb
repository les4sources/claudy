# Les notes du jour (post-its de l'agenda, `components/agenda/NoteDialog`). On
# revient à la page d'où l'on vient, la note à sa place ou l'erreur sous le champ.
class NotesController < BaseController
  include InertiaShared

  before_action :get_note, only: %i[update destroy]

  def create
    @note = Note.new(note_params)
    back_to_agenda(@note.save)
  end

  def update
    back_to_agenda(@note.update(note_params))
  end

  def destroy
    @note.soft_delete!(validate: false)
    back_to_agenda(true)
  end

  private

  def back_to_agenda(saved)
    return redirect_back(fallback_location: root_path) if saved

    redirect_back fallback_location: root_path, inertia: { errors: @note.errors.to_hash.transform_values(&:first) }
  end

  def get_note
    @note = Note.find(params[:id])
  end

  def note_params
    params.require(:note).permit(:body, :color, :date)
  end
end
