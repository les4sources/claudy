// L'échelle d'un graphe : un plafond rond (1, 2, 2,5, 5 ou 10 × une puissance de
// dix), parce qu'une graduation à 3 847 € ne se lit pas.
export const GRID_LINES = 4

export function roundCeiling(max: number): number {
  if (max <= 0) return 0
  const magnitude = 10 ** Math.floor(Math.log10(max))
  const factor = [1, 2, 2.5, 5, 10].find((step) => magnitude * step >= max) ?? 10
  return magnitude * factor
}

const number = new Intl.NumberFormat('fr-BE', { maximumFractionDigits: 1 })
const wholeNumber = new Intl.NumberFormat('fr-BE', { maximumFractionDigits: 0 })

// « 850 € », « 2,5 k€ », « 12 k€ » : une graduation tient en quelques signes.
export function shortEuros(cents: number): string {
  const euros = cents / 100
  if (euros < 1000) return `${wholeNumber.format(euros)} €`
  return `${(euros >= 10_000 ? wholeNumber : number).format(euros / 1000)} k€`
}

export const formatNumber = (value: number) => number.format(value)
export const plural = (count: number, one: string, many = `${one}s`) => `${number.format(count)} ${count > 1 ? many : one}`

// « 85,7 % » ; un tiret quand il n'y a pas de total.
export function shareOf(value: number, total: number): string {
  return total === 0 ? '—' : `${number.format((value * 100) / total)} %`
}
