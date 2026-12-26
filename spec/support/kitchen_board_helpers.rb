# La page Cuisine est en React : ce qu'elle affiche se lit dans les props
# (`Kitchen::BoardProps`), plus dans le HTML.
#
# À inclure dans le `describe` qui s'en sert, jamais pour tous les specs : ses
# noms courts écraseraient un `let` du même nom ailleurs.
module KitchenBoardHelpers
  def open_board(**params)
    get kitchen_orders_path(**params)
    expect(response).to have_http_status(:ok)
    board
  end

  def board = inertia.props.deep_stringify_keys
  def board_section(status) = board["sections"].find { |section| section["status"] == status }
  def section_orders(section) = section["groups"].flat_map { |group| group["orders"] }
  def board_orders(status = nil)
    (status ? [board_section(status)] : board["sections"]).flat_map { |section| section_orders(section) }
  end

  def board_order(order) = board_orders.find { |row| row["id"] == order.id }
  def current_view = board["views"].find { |view| view["current"] }&.fetch("label")
end
