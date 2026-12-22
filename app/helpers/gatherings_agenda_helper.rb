# Planning trimestriel de l'agenda des Sourciers (nouvelle interface, 2026-12-22).
module GatheringsAgendaHelper
  # La couleur d'une catégorie est un nom Tailwind saisi à la main ; ici sa
  # nuance 700, sur laquelle le texte blanc se lit. Un nom inconnu (« bleu
  # ciel ») garde le sarcelle de la maison.
  RIBBON_COLORS = {
    "red" => "#b91c1c", "orange" => "#c2410c", "amber" => "#b45309", "yellow" => "#a16207",
    "lime" => "#4d7c0f", "green" => "#15803d", "emerald" => "#047857", "teal" => "#0f766e",
    "cyan" => "#0e7490", "sky" => "#0369a1", "bleu ciel" => "#0369a1", "blue" => "#1d4ed8",
    "indigo" => "#4338ca", "violet" => "#6d28d9", "purple" => "#7e22ce", "fuchsia" => "#a21caf",
    "pink" => "#be185d", "rose" => "#be123c", "slate" => "#334155", "gray" => "#374151", "stone" => "#44403c"
  }.freeze

  def category_ribbon_color(category)
    "--rib: #{RIBBON_COLORS.fetch(category.color.to_s.strip.downcase, 'var(--ui-teal)')};"
  end

  def gathering_ribbon_color(gathering) = category_ribbon_color(gathering.object.gathering_category)

  # Dans la grille, la date se lit déjà : un rassemblement sans nom porte celui
  # de sa catégorie, sans « du 21 décembre 2026 ».
  def gathering_short_name(gathering)
    gathering.object.name.presence || gathering.object.gathering_category.name
  end

  # « Janvier – mars 2027 », « Décembre 2026 – février 2027 ».
  def agenda_quarter_title(first)
    last = first >> 2
    start = l(first, format: (first.year == last.year ? "%B" : "%B %Y")).capitalize
    "#{start} – #{l(last, format: '%B %Y').downcase}"
  end
end
