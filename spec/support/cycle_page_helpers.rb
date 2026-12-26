# Lire les écrans React des Cycles depuis leurs props.
module CyclePageHelpers
  # La page d'un membre sur un cycle ; les listes ont des clés camelCase en chaînes.
  def member_page(human, cycle)
    get organisation_member_path(human.id, cycle_id: cycle.id)
    expect(response).to have_http_status(:ok)
    inertia.props
  end

  # Ses actions en jeu, toutes catégories confondues.
  def live_rows(props) = props[:groups].flat_map { |group| group["actions"] }

  # L'action telle que la page la montre.
  def live_row(props, action) = live_rows(props).find { |row| row["id"] == action.id }
end
