import { Link } from '@inertiajs/react'

import { Icon } from '../ui'

// La période d'avant et celle d'après, à côté du titre qui dit laquelle on lit.
export function PeriodArrows({ unit, previousUrl, nextUrl }: { unit: 'Mois' | 'Année'; previousUrl: string; nextUrl: string }) {
  const [before, after] = unit === 'Mois' ? ['Mois précédent', 'Mois suivant'] : ['Année précédente', 'Année suivante']
  return (
    <>
      <Link className="ui-btn ui-btn-g" href={previousUrl} aria-label={before}>
        <Icon name="left" size={18} />
      </Link>
      <Link className="ui-btn ui-btn-g" href={nextUrl} aria-label={after}>
        <Icon name="right" size={18} />
      </Link>
    </>
  )
}
