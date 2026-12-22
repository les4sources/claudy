import type { Catalog } from './types'

// Un catalogue neuf par appel, pour les tests : chacun peut y poser ses occupations.
export function testCatalog(): Catalog {
  const formula = { group: '', detail: '', hours: '', starts: '16:00', ends: '17:00', min: 6, max: 15, capacity: '' }
  return {
    formulas: [
      { ...formula, id: 'jour', title: 'La journée au vert', nights: 0, starts: '08:00', ends: '18:00', min: 1 },
      { ...formula, id: 'r24', title: 'Le 24h résidentiel', nights: 1 },
      { ...formula, id: 'long', title: 'La longue mise au vert', nights: 2 },
    ],
    firstDay: '2026-12-23',
    lastDay: '2028-06-30',
    lodgings: [
      { id: 1, name: 'La Chevêche', beds: 8, detail: '', busy: [], closed: [] },
      { id: 2, name: 'La Hulotte', beds: 16, detail: '', busy: [], closed: [] },
      { id: 3, name: 'Le Grand-Duc', beds: 24, detail: '', busy: [], closed: [] },
    ],
    tiny: { id: 4, name: 'Tiny house', busy: [], closed: [], nightCents: 9500 },
    halls: [
      { id: 'petite_salle', name: 'Petite Salle', detail: 'Idéale pour 15 personnes', busy: [] },
      { id: 'grande_salle', name: 'Grande Salle', detail: '', busy: [] },
      { id: 'deux_salles', name: 'Les 2 salles', detail: '', busy: [] },
    ],
    experiences: {
      donkeys: { name: 'Rencontre avec le troupeau d’ânes', max: 15, fixedCents: 12000, priceCents: 0, minimumCents: 0, cautionCents: null },
      disc: { name: 'Découverte du disc-golf', max: 15, fixedCents: 0, priceCents: 1000, minimumCents: 5000, cautionCents: 5000 },
    },
    moments: [{ id: 'semaine', label: 'En semaine' }],
    meals: [],
    organizationTypes: ['ASBL', 'Autre'],
    countries: [{ value: 'BE', label: 'Belgique' }],
  }
}
