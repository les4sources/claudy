# Où l'on revient après un geste dans un projet : l'onglet où la chose se trouve.
module ProjectPlace
  private

  def topic_place(topic) = project_path(topic.project_id, vue: "discussions", sujet: topic.id)
  def note_place(note, **extra) = project_path(note.project_id, vue: "notes", note: note.id, **extra)
  def task_place(task) = project_path(task.project_id, vue: "taches", tache: task.id)

  # Le refus d'un service ou d'un modèle : ses erreurs sous les champs, sinon
  # un message.
  def refuse_to(path, record, message)
    errors = record&.errors&.to_hash.to_h.transform_values(&:first)
    return redirect_to(path, alert: message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
