# La fiche d'un séjour (React) vue par les request specs : ses données en JSON,
# les mêmes pour la page et pour le panneau (`Stays::SheetProps`).
#
# À inclure dans le `describe` qui s'en sert, jamais pour tous les specs : ses
# noms courts écraseraient un `let` du même nom ailleurs.
module StaySheetHelpers
  def sheet_of(stay)
    get stay_path(stay), as: :json
    expect(response).to have_http_status(:ok)
    sheet
  end

  # La fiche à jour renvoyée par un geste envoyé `as: :json`.
  def sheet = response.parsed_body["sheet"]
  def sheet_notice = response.parsed_body["notice"]
  def sheet_alert = response.parsed_body["alert"]
end
