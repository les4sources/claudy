# frozen_string_literal: true

module Gatherings
  # Les couleurs d'un type de rassemblement. En base, un nom Tailwind (il a
  # longtemps été tapé à la main) ; à l'écran sa nuance 700, sur laquelle le
  # texte blanc se lit. Un nom inconnu garde le sarcelle de la maison.
  module Palette
    COLORS = {
      "red" => ["Rouge", "#b91c1c"], "orange" => ["Orange", "#c2410c"], "amber" => ["Ambre", "#b45309"],
      "yellow" => ["Jaune", "#a16207"], "lime" => ["Citron vert", "#4d7c0f"], "green" => ["Vert", "#15803d"],
      "emerald" => ["Émeraude", "#047857"], "teal" => ["Sarcelle", "#0f766e"], "cyan" => ["Cyan", "#0e7490"],
      "sky" => ["Bleu ciel", "#0369a1"], "blue" => ["Bleu", "#1d4ed8"], "indigo" => ["Indigo", "#4338ca"],
      "violet" => ["Violet", "#6d28d9"], "purple" => ["Pourpre", "#7e22ce"], "fuchsia" => ["Fuchsia", "#a21caf"],
      "pink" => ["Rose", "#be185d"], "rose" => ["Framboise", "#be123c"], "slate" => ["Ardoise", "#334155"],
      "gray" => ["Gris", "#374151"], "stone" => ["Pierre", "#44403c"]
    }.freeze
    # Tapé en français avant que la couleur ne se choisisse.
    ALIASES = { "bleu ciel" => "sky" }.freeze
    UNKNOWN = "var(--ui-teal)"

    module_function

    # Le nom rangé dans la palette, nil quand il n'y est pas.
    def key(name)
      wanted = name.to_s.strip.downcase
      wanted = ALIASES.fetch(wanted, wanted)
      wanted if COLORS.key?(wanted)
    end

    def css(name) = COLORS.dig(key(name), 1) || UNKNOWN

    def options = COLORS.map { |value, (label, color)| { value: value, label: label, color: color } }
  end
end
