// Montants tapés à la main dans les écrans React : « 12,50 », « 12.5 »,
// « 1 200 », « 1.200 », « 1.200,50 », « -3 ». Rails stocke des centimes.

// Le texte en centimes, ou null s'il ne se lit pas comme un montant.
export function toCents(text: string): number | null {
  let cleaned = text.replace(/[\s\u00a0\u202f€]/g, '')
  if (cleaned === '') return null
  // « 1.200 », « 1.200,50 » : suivi de trois chiffres, le point sépare les
  // milliers (il y a au plus deux décimales). « 12.50 » reste douze cinquante.
  if (/^-?[1-9]\d{0,2}(\.\d{3})+(,\d{1,2})?$/.test(cleaned)) cleaned = cleaned.replace(/\./g, '')
  cleaned = cleaned.replace(',', '.')
  if (!/^-?(\d+(\.\d{1,2})?|\.\d{1,2})$/.test(cleaned)) return null
  return Math.round(parseFloat(cleaned) * 100)
}

// Un montant illisible n'est pas zéro : on le dit, on ne l'envoie pas.
export const UNREADABLE_AMOUNT = 'Je ne lis pas ce montant. Écris-le comme « 12,50 » ou « 1 200 ».'
export const isUnreadable = (text: string) => text.trim() !== '' && toCents(text) === null

// Des centimes en texte à taper (« 1250 » → « 12,50 »), pour préremplir un champ.
export function centsToInput(cents: number | null | undefined): string {
  if (cents === null || cents === undefined) return ''
  const sign = cents < 0 ? '-' : ''
  const abs = Math.abs(cents)
  const units = Math.floor(abs / 100)
  const rest = abs % 100
  return rest === 0 ? `${sign}${units}` : `${sign}${units},${String(rest).padStart(2, '0')}`
}

const euros = new Intl.NumberFormat('fr-BE', { style: 'currency', currency: 'EUR' })

// Des centimes à lire (« 123450 » → « 1 234,50 € »), signe « − » typographique.
export function formatCents(cents: number): string {
  return euros.format(cents / 100).replace('-', '−')
}

const wholeEuros = new Intl.NumberFormat('fr-BE', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })

// À l'euro près, quand les centimes n'apprennent rien (un budget annuel).
export function formatEuros(cents: number): string {
  return wholeEuros.format(roundToEuro(cents) / 100).replace('-', '−')
}

// Un demi-euro s'arrondit pareil au-dessus et au-dessous de zéro : sinon une
// charge de 185,50 € se lit 186 € et le résultat −185 €.
export function roundToEuro(cents: number): number {
  return Math.sign(cents) * Math.round(Math.abs(cents) / 100) * 100 || 0
}
