# Lire la coquille d'un écran React (`Shell::Props`) dans la page rendue : la
# barre latérale, les barres de section, le menu du compte. Les clés sont en
# camelCase et en chaînes, comme React les reçoit.
module ShellHelpers
  def shell
    data = Nokogiri::HTML(response.body).at_css("script[data-page='app']")
    raise "La page n'est pas un écran React" unless data

    JSON.parse(data.text).fetch("props").fetch("shell")
  end

  # Les entrées de la barre latérale, pied compris.
  def sidebar = shell["groups"].flat_map { |group| group["entries"] } + shell["footer"]

  def current_sidebar_label = sidebar.find { |entry| entry["current"] }&.fetch("label")

  # Une barre de section, par son nom (`:home`, `:accounting`…) ; nil si l'écran
  # ne la montre pas.
  def subnav(id) = shell["subnavs"].find { |bar| bar["id"] == id.to_s }

  # Tous ses liens, ceux des menus compris.
  def subnav_links(id) = subnav(id).fetch("entries").flat_map { |entry| entry["entries"] || entry }

  def subnav_labels(id) = subnav_links(id).pluck("label")

  def current_subnav_label(id) = subnav_links(id).find { |link| link["current"] }&.fetch("label")
end

RSpec.configure { |config| config.include ShellHelpers, type: :request }
