import { Segmented } from '../ui'

export type YearProps = { year: number; previousYear: number | null; nextYear: number }
export type Month = { month: number; label: string; upcoming: boolean }

// L'année affichée, entre la précédente et la suivante.
export function YearChoice({ year, previousYear, nextYear }: YearProps) {
  return (
    <Segmented
      label="Année"
      items={[previousYear, year, nextYear]
        .filter((value): value is number => value !== null)
        .map((value) => ({ label: String(value), href: `?year=${value}`, current: value === year }))}
    />
  )
}

// Un mois à venir reste lisible, en retrait.
export const monthRow = (month: Month) => (month.upcoming ? 'is-muted' : undefined)
