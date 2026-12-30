// Une partie du formulaire d'un séjour. Pas la `Card` à arche des autres
// écrans : ici on travaille, un cadre droit et un titre suffisent (Michael,
// 2026-12-30).
import { useId, type ReactNode } from 'react'

export function Block({ title, badge, children }: { title: string; badge?: ReactNode; children: ReactNode }) {
  const id = useId()
  return (
    <section className="ui-sf-block" aria-labelledby={id}>
      <h2 id={id}>
        {title}
        {badge && <small>{badge}</small>}
      </h2>
      {children}
    </section>
  )
}
