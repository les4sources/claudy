// Données d'exemple du catalogue : inventées, fixes (les captures et les
// tests restent stables). Aucune ne vient de la base.
import type { AvatarPerson, Photo, SelectOption } from '../ui'

export type Person = AvatarPerson & { id: number }

export const PEOPLE: Person[] = [
  { id: 1, name: 'Camille Dufour', initials: 'CD', tone: 'y', photoUrl: null },
  { id: 2, name: 'Noé Lambert', initials: 'NL', tone: 'g', photoUrl: null },
  { id: 3, name: 'Inès Renard', initials: 'IR', tone: 'b', photoUrl: null },
  { id: 4, name: 'Jules Martin', initials: 'JM', tone: 'o', photoUrl: null },
  { id: 5, name: 'Léa Fontaine', initials: 'LF', tone: 'sand', photoUrl: null },
  { id: 6, name: 'Hugo Dubois', initials: 'HD', tone: 'y', photoUrl: null },
  { id: 7, name: 'Zoé Lemaire', initials: 'ZL', tone: 'g', photoUrl: null },
  { id: 8, name: 'Élise Moreau', initials: 'ÉM', tone: 'b', photoUrl: null },
  { id: 9, name: 'Sacha Petit', initials: 'SP', tone: 'o', photoUrl: null },
  { id: 10, name: 'Théo Simon', initials: 'TS', tone: 'sand', photoUrl: null },
]

export const ACCOUNTS: SelectOption[] = [
  { value: '601100', label: '601100 · Achats alimentaires' },
  { value: '604000', label: '604000 · Achats de services' },
  { value: '610000', label: '610000 · Loyers et charges' },
  { value: '612000', label: '612000 · Entretien et réparations' },
  { value: '613000', label: '613000 · Fournitures de bureau' },
  { value: '614000', label: '614000 · Publicité et communication' },
  { value: '615000', label: '615000 · Énergie (eau, gaz, électricité)' },
  { value: '616000', label: '616000 · Assurances' },
  { value: '617000', label: '617000 · Frais de déplacement' },
  { value: '618000', label: '618000 · Honoraires' },
  { value: '619000', label: '619000 · Frais bancaires' },
  { value: '620000', label: '620000 · Rémunérations' },
]

export type StayRow = {
  id: number
  name: string
  type: 'gite' | 'chambres' | 'camping' | 'salle'
  arrival: string
  arrivalLabel: string
  nights: number
  status: 'wait' | 'pre' | 'ok' | 'no'
  totalCents: number
  paidCents: number
}

export const STAY_TYPES: Record<StayRow['type'], string> = { gite: 'Gîte', chambres: 'Chambres', camping: 'Camping', salle: 'Salle' }
export const STAY_STATUS: Record<StayRow['status'], string> = { wait: 'En attente', pre: 'Pré-confirmé', ok: 'Confirmé', no: 'Annulé' }

const NAMES = [
  'Famille Dupont', 'Scouts de Ciney', 'Atelier Terre & Feu', 'Mariage Lucas et Anna', 'Retraite Yoga Namur',
  'Classe verte Profondeville', 'Chorale Saint-Rémy', 'Week-end Durand', 'Séminaire Coop Nord', 'Anniversaire de Lina',
  'Stage de vannerie', 'Famille Nguyen', 'Club cycliste Dinant', 'Formation jardin-forêt', 'Week-end entre amis',
  'Famille Bertrand', 'Groupe de marche Ardenne', 'Résidence d’artistes', 'Famille Van den Berg', 'Camp d’été Patro',
  'Réunion de famille Collard', 'Stage d’herboristerie', 'Fête des voisins', 'Groupe théâtre Rixensart',
]
const TYPES: StayRow['type'][] = ['gite', 'chambres', 'camping', 'salle']
const STATUSES: StayRow['status'][] = ['ok', 'pre', 'wait', 'ok', 'no', 'ok']
const MONTHS = ['janvier', 'février', 'mars', 'avril']

export const STAYS: StayRow[] = NAMES.map((name, index) => {
  const day = (index * 3) % 28 + 1
  const month = Math.floor(index / 7)
  const totalCents = 24000 + ((index * 7919) % 180000)
  const status = STATUSES[index % STATUSES.length]
  return {
    id: 1400 + index * 7,
    name,
    type: TYPES[index % TYPES.length],
    arrival: `2027-${String(month + 1).padStart(2, '0')}-${String(day).padStart(2, '0')}`,
    arrivalLabel: `${day} ${MONTHS[month]}`,
    nights: (index % 4) + 1,
    status,
    totalCents,
    paidCents: status === 'ok' ? totalCents : status === 'pre' ? Math.round(totalCents * 0.3) : 0,
  }
})

export const COMMENTS = [
  {
    id: 1,
    author: PEOPLE[0],
    at: 'lundi 14 décembre à 9h12',
    html: '<p>J’ai appelé le client : ils arrivent vers <strong>17h</strong>, pas avant.</p>',
  },
  {
    id: 2,
    author: PEOPLE[2],
    at: 'lundi 14 décembre à 10h40',
    html: '<p>Parfait. Je prépare le gîte le matin et je laisse la clé dans la boîte.</p>',
    mine: true,
  },
  {
    id: 3,
    author: PEOPLE[3],
    at: 'mardi 15 décembre à 8h05',
    html: '<p>Pensez au bois pour le poêle : il en reste deux paniers.</p>',
  },
]

// Des « photos » dessinées (SVG), pour une galerie sans dépendre de fichiers.
function scene(sky: string, hill: string, ground: string, sun: string) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 300"><rect width="400" height="300" fill="${sky}"/><circle cx="300" cy="80" r="34" fill="${sun}"/><path d="M0 200 Q100 120 200 180 T400 160 V300 H0Z" fill="${hill}"/><path d="M0 240 Q120 200 240 235 T400 225 V300 H0Z" fill="${ground}"/></svg>`
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`
}

export const PHOTOS: Photo[] = [
  ['#cfe3e0', '#5f8f6b', '#3e6a4c', '#eac20b', 'Le verger au printemps'],
  ['#f3d9c7', '#a2431f', '#6f3a1f', '#fcf4cc', 'Coucher de soleil sur la prairie'],
  ['#e4ecff', '#3a63b8', '#224246', '#ffffff', 'La mare en hiver'],
  ['#fcf4cc', '#00a96d', '#00744b', '#eac20b', 'Le potager en juillet'],
  ['#efe9df', '#7a8d8f', '#4b6265', '#f3f6f5', 'Brume sur la vallée'],
  ['#dcf3ea', '#2e585d', '#182f32', '#eac20b', 'La forêt-jardin'],
].map(([sky, hill, ground, sun, alt], index) => {
  const url = scene(sky, hill, ground, sun)
  return { id: index + 1, url, thumbUrl: url, alt, caption: alt }
})
