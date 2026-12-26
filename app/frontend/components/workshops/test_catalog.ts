import { testCatalog as retreats } from '../retreats/test_catalog'
import type { Catalog } from './types'

// Un catalogue neuf par appel, pour les tests : chacun peut y poser ses occupations.
export function testCatalog(): Catalog {
  const { experiences, moments, countries, halls } = retreats()
  const formula = { group: '', detail: '', hours: '', starts: '13:00', min: 8, max: 50, capacity: '' }
  return {
    types: ['Yoga ou méditation', 'Autre'],
    formulas: [
      { ...formula, id: 'jour', title: 'Une journée', nights: 0, arrivals: null, starts: '08:00', min: 1, max: 80 },
      { ...formula, id: 'weekend', title: 'Le week-end', nights: 2, arrivals: [5] },
      { ...formula, id: 'trois_jours', title: 'Trois jours en semaine', nights: 2, arrivals: [1, 2] },
      { ...formula, id: 'semaine', title: 'La semaine', nights: 4, arrivals: [1] },
      { ...formula, id: 'libre', title: 'Une autre durée', nights: null, arrivals: null },
    ],
    maxNights: 14, maxBeds: 25, maxCampers: 25, campingMonths: [4, 5, 6, 7, 8, 9, 10],
    firstDay: '2026-12-27', lastDay: '2028-06-30',
    lodgings: [
      { id: 1, name: 'La Chevêche', beds: 8, detail: '', busy: [], closed: [] },
      { id: 2, name: 'La Hulotte', beds: 15, detail: '', busy: [], closed: [] },
      { id: 3, name: 'Le Grand-Duc', beds: 25, detail: '', busy: [], closed: [] },
    ],
    tiny: { id: 4, name: 'Tiny house', busy: [], closed: [], nightCents: 9500, beds: 2 },
    fullPackageLodging: 'Le Grand-Duc',
    halls: halls.map((hall) => ({ ...hall, max: hall.id === 'petite_salle' ? 20 : 80 })),
    kitchen: { busy: [], fridayEvenings: [] },
    setups: ['Au sol'],
    catering: [{ id: 'autonomie', label: 'On cuisine nous-mêmes' }, { id: 'traiteur', label: 'Un traiteur' }],
    recurring: ['Oui', 'Non'],
    experiences, moments, countries,
    organizerTypes: ['Indépendant·e'],
    prices: { campingCents: 750, linenSingleCents: 1000, linenDoubleCents: 2000 },
  }
}
