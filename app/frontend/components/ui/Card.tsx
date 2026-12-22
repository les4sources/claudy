import { useId, type ReactNode } from 'react'

import { useWentOut } from './useWentOut'

// Carte de la nouvelle interface, titre accessible, coiffée de l'arche de la
// fenêtre (choix de Michael, 2026-12-21).
//
// `waiting` : combien de choses attendent une réponse ICI. Au-dessus de zéro,
// la carte s'allume en jaune et le dit en toutes lettres ; quand la dernière est
// réglée, sa lumière se retire et elle le dit aussi. `badge` : un simple
// compte (« 12 porteurs »), qui n'allume rien. `sub` : une précision sous le titre.
export function Card({ title, sub, badge, waiting, children }: { title: string; sub?: ReactNode; badge?: ReactNode; waiting?: number; children: ReactNode }) {
  const id = useId()
  const lit = waiting !== undefined && waiting > 0
  const wentOut = useWentOut(waiting, title) > 0
  return (
    <section className={`ui-card ui-card-arch${lit ? ' is-lit' : wentOut ? ' is-out' : ''}`} aria-labelledby={id}>
      <div className="ui-arch">
        <h2 className="ui-arch-t" id={id}>
          {title}
          {badge !== undefined && <span className="ui-arch-n">{badge}</span>}
        </h2>
        {sub && <p className="ui-arch-s">{sub}</p>}
        {waiting !== undefined && (
          <p className="ui-arch-w">
            {lit && (waiting === 1 ? '1 attend' : `${waiting} attendent`)}
            <span role="status">{wentOut && 'Plus rien n’attend'}</span>
          </p>
        )}
      </div>
      <div className="ui-card-b">{children}</div>
    </section>
  )
}
