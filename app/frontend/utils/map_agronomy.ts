// L'état du sol lu dans les plantes bio-indicatrices : les mêmes couleurs sur
// la carte (`map_bioindicators.js`), dans la liste et sur la fiche. Elles
// reprennent `BioindicatorVocabulary::AGRONOMY_COLORS`.
export const AGRONOMY_COLORS: Record<string, string> = { degraded: '#B42318', degrading: '#D9A21B', balanced: '#2E7D4F' }

// Un relevé qui attend son analyse.
export const PENDING_COLOR = '#78716C'

// Le triangle de l'état du sol (tracé 24 × 24).
export const AGRONOMY_TRIANGLE = '<path d="M12 4 21 19.5H3Z" fill="currentColor" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round"/>'
