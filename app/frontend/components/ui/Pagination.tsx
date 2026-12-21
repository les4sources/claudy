import { Link } from '@inertiajs/react'

import { Icon } from './Icon'

// Pages d'une longue liste : précédente, quelques numéros autour de la page
// en cours, suivante, et « 41 à 60 sur 312 ». Chaque page est une adresse.
// Remplace `will_paginate` / `pagy` des vues Slim.
export function Pagination({
  page,
  pages,
  hrefFor,
  total,
  perPage,
}: {
  page: number
  pages: number
  hrefFor: (page: number) => string
  total?: number
  perPage?: number
}) {
  if (pages <= 1) return null
  const numbers = pageWindow(page, pages)
  return (
    <nav className="ui-pag" aria-label="Pages">
      {total !== undefined && perPage !== undefined && (
        <span className="ui-pag-t">
          {(page - 1) * perPage + 1} à {Math.min(page * perPage, total)} sur {total}
        </span>
      )}
      <div className="ui-pag-l">
        {page > 1 ? (
          <Link className="ui-pag-i" href={hrefFor(page - 1)} rel="prev" aria-label="Page précédente">
            <Icon name="left" size={16} />
          </Link>
        ) : null}
        {numbers.map((n, index) =>
          n === null ? (
            <span key={`gap-${index}`} className="ui-pag-gap" aria-hidden="true">
              …
            </span>
          ) : (
            <Link key={n} className="ui-pag-i" href={hrefFor(n)} aria-current={n === page ? 'page' : undefined}>
              {n}
            </Link>
          ),
        )}
        {page < pages ? (
          <Link className="ui-pag-i" href={hrefFor(page + 1)} rel="next" aria-label="Page suivante">
            <Icon name="right" size={16} />
          </Link>
        ) : null}
      </div>
    </nav>
  )
}

// 1 … 4 5 [6] 7 8 … 20
export function pageWindow(page: number, pages: number): (number | null)[] {
  const wanted = new Set([1, pages, page - 1, page, page + 1].filter((n) => n >= 1 && n <= pages))
  const sorted = [...wanted].sort((a, b) => a - b)
  const out: (number | null)[] = []
  sorted.forEach((n, index) => {
    if (index > 0 && n - sorted[index - 1] > 1) out.push(n - sorted[index - 1] === 2 ? n - 1 : null)
    out.push(n)
  })
  return out
}
