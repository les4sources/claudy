// Une plante en un coup d'œil : la couleur de sa santé, le pictogramme de sa
// strate. Les mêmes sur la carte (`map_plants.js`), dans les listes
// (`PlantThumb`) et dans sa fiche (`PlantsHelper` côté Ruby).
const PLANT_HEALTH_COLORS: Record<string, string> = {
  healthy: '#1F5F4A',
  worrying: '#E0A351',
  sick: '#C2553F',
}
const PLANT_UNKNOWN_COLOR = '#7C8F86'
const PLANT_DEAD_COLOR = '#A8A29E'

// Tracés 24 × 24, trait `currentColor`. Clés = `Plant::STRATA` côté Rails.
const POLLARD = '<path d="M10 22V12h4v10"/><path d="M10 12 6 4M12 12V3M14 12l4-8"/>'
const CLIMBER = '<path d="M12 22V3"/><path d="M12 7c3 0 4 2 4 4s-2 3-4 3M12 14c-3 0-4 2-4 3.5"/>'
export const STRATUM_GLYPHS: Record<string, string> = {
  tree: '<circle cx="12" cy="9" r="6"/><path d="M12 15v7"/>',
  coppice: '<circle cx="8" cy="9" r="4"/><circle cx="16" cy="9" r="4"/><path d="M8 13l4 9 4-9"/>',
  pollard: POLLARD,
  food_pollard: POLLARD,
  espalier: '<path d="M12 22V4M12 9H5M12 9h7M12 15H6M12 15h6"/>',
  shrub: '<path d="M4 18a4 4 0 0 1 3-6 5 5 0 0 1 10 0 4 4 0 0 1 3 6z"/><path d="M12 18v4"/>',
  subshrub: '<path d="M6 19a3 3 0 0 1 3-5 3 3 0 0 1 6 0 3 3 0 0 1 3 5z"/><path d="M12 19v3"/>',
  herbaceous: '<path d="M12 22V10"/><path d="M12 14c-4 0-6-3-6-7 4 0 6 3 6 7zM12 12c0-4 2-7 6-7 0 4-2 7-6 7z"/>',
  climber: CLIMBER,
  vine: CLIMBER,
  groundcover: '<path d="M2 17c3-4 5-4 7 0 2-4 4-4 6 0 2-4 4-4 7 0"/><path d="M2 21h20"/>',
  aquatic: '<path d="M12 3c-3 4-6 7-6 11a6 6 0 0 0 12 0c0-4-3-7-6-11z"/>',
}

export function plantColor(plant: { dead?: boolean; health?: string | null }) {
  if (plant.dead) return PLANT_DEAD_COLOR
  return PLANT_HEALTH_COLORS[plant.health ?? ''] ?? PLANT_UNKNOWN_COLOR
}
