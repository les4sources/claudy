module Projects
  # Les notes d'un projet : chacun les corrige, l'historique garde tout.
  class NotesController < BaseController
    before_action :set_note, except: :create

    # Un titre suffit : la note s'ouvre aussitôt, prête à écrire.
    def create
      note = @project.notes.build(title: params.dig(:note, :title), author: current_user, editor: current_user)
      return redirect_to(note_place(note, ecrire: 1)) if note.save

      refuse_to back, note, "La note n’a pas pu être créée."
    end

    def update
      if @note.update(params.require(:note).permit(:title, :body).merge(editor: current_user))
        redirect_to note_place(@note), notice: "La note est enregistrée."
      else
        refuse_to note_place(@note), @note, "La note n’a pas pu être enregistrée."
      end
    end

    # Remettre un texte d'avant : une modification de plus, rien ne se perd.
    def restore
      former = @note.former_versions.find { |version| version.id == params[:version].to_i }
      return redirect_to(note_place(@note), alert: "Cette version n’existe plus.") if former.nil?

      @note.update!(title: former.title, body: former.html, editor: current_user)
      redirect_to note_place(@note), notice: "Le texte d’avant est remis."
    end

    def destroy
      @note.soft_delete!(validate: false)
      redirect_to project_path(@project, vue: "notes"), notice: "La note « #{@note.title} » est supprimée."
    end

    private

    def set_note
      @note = @project.notes.find(params[:id])
    end
  end
end
