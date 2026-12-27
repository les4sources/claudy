# Les réponses aux fiches de la carte (React, `components/map/sheets`), en JSON :
#
# - `render_sheet` : la fiche à jour (`Maps::Sheets`), un message, et `event` =
#   ce que la carte doit refaire (`saved`, `deleted`, `unplaced`, `created`,
#   `comments` ; voir `MapEngine#onSheetEvent`) ;
# - `refuse_sheet` : 422 avec les seules erreurs, la saisie reste à l'écran.
#
# Une fiche ouverte comme une page (lien collé dans la barre d'adresse) mène à la
# carte, centrée sur l'objet.
module MapSheetResponse
  extend ActiveSupport::Concern

  private

  def render_sheet(record, event: nil, notice: nil, status: :ok)
    sheet = record && Maps::Sheets.for(record, view: helpers).to_h
    render_map_data({ sheet: sheet, event: event, notice: notice }, status: status)
  end

  def refuse_sheet(errors, status: :unprocessable_content)
    render json: { errors: Array(errors).uniq }, status: status
  end

  # Les mêmes clés que dans une page Inertia : snake_case ici, camelCase là-bas.
  def render_map_data(data, status: :ok)
    render json: InertiaRails.configuration.prop_transformer(props: data), status: status
  end

  def saved_event(feature) = { type: "saved", id: feature.id, layer_id: feature.map_layer_id.to_s }
  def deleted_event(feature) = { type: "deleted", id: feature.id, layer_id: feature.map_layer_id.to_s }

  # Vrai si la page a été ouverte hors de la carte : l'action s'arrête là.
  def left_for_map?(**target)
    return false unless request.format.html?

    redirect_to map_path(target.compact)
    true
  end

  # Les photos, l'une après l'autre : déjà envoyées par le navigateur, elles
  # arrivent en identifiants signés.
  def attach_photos(record, photos)
    photos = Array(photos).compact_blank
    record.photos.attach(photos) if photos.any?
  end
end
