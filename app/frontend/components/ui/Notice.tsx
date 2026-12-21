import type { ReactNode } from 'react'

import { STATUS_SHAPES } from './glyphs'

export type NoticeTone = 'info' | 'ok' | 'todo' | 'no'

const SHAPE: Record<NoticeTone, keyof typeof STATUS_SHAPES> = { info: 'pre', ok: 'ok', todo: 'todo', no: 'no' }

// Un ENCART dans la page : une aide (« Comment ça marche »), un point
// d'attention (« 3 factures attendent ta validation »), un blocage (« Le mois
// est arrêté : plus rien ne s'y écrit »). Forme + mot, comme les statuts.
// Ce n'est pas un message après un geste : ça, c'est `Flash`.
export function Notice({
  tone = 'info',
  title,
  children,
  action,
}: {
  tone?: NoticeTone
  title?: string
  children: ReactNode
  action?: ReactNode
}) {
  return (
    <div className={`ui-notice ui-notice-${tone}`} role={tone === 'no' ? 'alert' : undefined}>
      <svg className="ui-notice-ico" viewBox="0 0 12 12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES[SHAPE[tone]] }} />
      <div className="ui-notice-b">
        {title && <p className="ui-notice-t">{title}</p>}
        <div className="ui-notice-p">{children}</div>
      </div>
      {action && <div className="ui-notice-a">{action}</div>}
    </div>
  )
}

// En attendant les données (un cadre paresseux, une recherche) : des lignes
// grises à la forme du contenu, jamais un écran blanc ni une roue seule.
export function Skeleton({ lines = 3, label = 'Chargement…' }: { lines?: number; label?: string }) {
  return (
    <div className="ui-skel" role="status" aria-label={label}>
      {Array.from({ length: lines }, (_, index) => (
        <span key={index} className="ui-skel-l" style={{ width: `${92 - ((index * 17) % 40)}%` }} />
      ))}
    </div>
  )
}
