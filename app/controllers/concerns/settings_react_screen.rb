# Ce que partagent les écrans React de Paramètres. À inclure dans un contrôleur
# qui hérite d'`InertiaController`.
module SettingsReactScreen
  private

  # La barre des sections de Paramètres, l'entrée allumée dans la barre latérale
  # et le titre sur téléphone ne se lisent que de ce drapeau.
  def set_presenters
    @settings_view = true
  end

  # Les erreurs d'un modèle, un message par champ. Un montant se tape en euros :
  # l'erreur de `price_cents` va au champ `price`.
  def form_errors(record)
    record.errors.to_hash.to_h { |field, messages| [field.to_s.delete_suffix("_cents").to_sym, messages.first] }
  end

  # Un envoi refusé revient au formulaire : chaque message sous son champ, sinon
  # en tête de page quand ce n'est pas un champ qui bloque.
  def refuse(record, path, message = "Une erreur est survenue.")
    errors = form_errors(record)
    return redirect_to(path, alert: message) if errors.empty?

    redirect_to path, inertia: { errors: errors }
  end
end
