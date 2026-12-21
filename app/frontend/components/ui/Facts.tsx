import type { ReactNode } from 'react'

export type Fact = { label: string; value: ReactNode }

// Une FICHE : libellé → valeur (`dl.ui-dl`), deux colonnes sur ordinateur,
// libellé au-dessus de la valeur sur téléphone. Une valeur absente se dit
// (« Pas encore renseigné »), elle ne laisse pas un trou.
// Remplace les `dl/dt/dd` écrits à la main (54 écrans).
export function Facts({ items, missing = 'Pas encore renseigné' }: { items: Fact[]; missing?: string }) {
  return (
    <dl className="ui-dl">
      {items.map((item) => (
        <FactRow key={item.label} item={item} missing={missing} />
      ))}
    </dl>
  )
}

function FactRow({ item, missing }: { item: Fact; missing: string }) {
  const empty = item.value === null || item.value === undefined || item.value === ''
  return (
    <>
      <dt>{item.label}</dt>
      <dd className={empty ? 'ui-muted' : undefined}>{empty ? missing : item.value}</dd>
    </>
  )
}
