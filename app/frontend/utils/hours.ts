const NUMBER = new Intl.NumberFormat('fr-BE', { maximumFractionDigits: 2, useGrouping: false })
const ROUNDED = new Intl.NumberFormat('fr-BE', { maximumFractionDigits: 1, useGrouping: false })

// Une durée en heures, sans espace, comme on écrit « 14h » : « 3h », « 12,5h ».
export const hours = (value: number) => `${NUMBER.format(value)}h`
// Une moyenne ou un rythme : à une décimale.
export const roughHours = (value: number) => `${ROUNDED.format(value)}h`

// Une durée tapée (« 1,5 », « 1.5 ») ; `null` si ça ne se lit pas.
export function readHours(text: string): number | null {
  const value = Number(text.trim().replace(',', '.'))
  return Number.isFinite(value) && value >= 0 ? value : null
}
