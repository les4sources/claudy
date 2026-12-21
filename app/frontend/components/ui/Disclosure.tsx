import type { ReactNode } from 'react'

// Un REPLI : ce qui sert rarement reste fermé (« Voir les 12 lignes
// passées », « Détails techniques »). `<details>` natif : clavier et lecteur
// d'écran sans effort, ouvert à l'impression.
export function Disclosure({
  summary,
  children,
  open = false,
  count,
}: {
  summary: string
  children: ReactNode
  open?: boolean
  count?: number
}) {
  return (
    <details className="ui-disc" open={open}>
      <summary>
        <svg className="ui-disc-chev" viewBox="0 0 12 12" width="12" height="12" aria-hidden="true">
          <path d="M4 2.5 7.5 6 4 9.5" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
        </svg>
        {summary}
        {count !== undefined && <span className="ui-tab-n">{count}</span>}
      </summary>
      <div className="ui-disc-b">{children}</div>
    </details>
  )
}
