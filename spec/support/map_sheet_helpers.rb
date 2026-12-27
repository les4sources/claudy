# Les fiches et les listes de la carte (React) vues par les request specs : leurs
# données en JSON (`MapSheetResponse`), clés en camelCase comme à l'écran.
#
# À inclure dans le `describe` qui s'en sert, jamais pour tous les specs : ses
# noms courts écraseraient un `let` du même nom ailleurs.
module MapSheetHelpers
  # Ce que l'écran demande (`components/map/sheets/api.ts`).
  def sheet_format = { "Accept" => "application/vnd.claudy.sheet+json" }

  def sheet_at(path)
    map_data_at(path)["sheet"]
  end

  # Une liste du panneau (relevés, plantes à placer, lieux à tracer).
  def map_data_at(path)
    get path, headers: sheet_format
    expect(response).to have_http_status(:ok)
    map_data
  end

  # La réponse d'un geste : la fiche à jour, ce que la carte doit refaire, le
  # message ; en cas de refus, les seules erreurs.
  def map_data = JSON.parse(response.body)
  def sheet = map_data["sheet"]
  def sheet_event = map_data["event"]
  def sheet_notice = map_data["notice"]
  def sheet_errors = map_data["errors"].join(" ")
end
