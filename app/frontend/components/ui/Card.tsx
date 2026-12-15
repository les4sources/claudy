import { useId, type ReactNode } from 'react'

// Carte de la nouvelle interface (`section.ui-card`), titre accessible.
export function Card({ title, badge, children }: { title: string; badge?: ReactNode; children: ReactNode }) {
  const id = useId()
  return (
    <section className="ui-card" aria-labelledby={id}>
      <div className="ui-card-h">
        <h2 className="ui-h3" id={id}>
          {title}
          {badge !== undefined && <span className="ui-pill-y">{badge}</span>}
        </h2>
      </div>
      <div className="ui-card-b">{children}</div>
    </section>
  )
}
