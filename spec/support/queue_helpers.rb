# La file « À affecter » en React : la page lit ses lignes dans `list`, et un
# geste revient à la file avec la seule ligne touchée (`touched`).
module QueueHelpers
  def lignes_de_file = inertia.props[:list]["days"].flat_map { |day| day["lines"] }
  def ligne_de_file(entry) = lignes_de_file.find { |line| line["id"] == entry.id }
  def titres_de_file = lignes_de_file.map { |line| line["title"] }

  # Les en-têtes d'un geste fait depuis un écran.
  def venant_de(path) = { "Referer" => "http://www.example.com#{path}" }

  # La ligne que le geste vient de toucher, telle que la file la reçoit.
  def ligne_touchee
    follow_redirect!
    inertia.props[:touched]
  end
end
