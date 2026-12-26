import { router } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { Badge, Dialog, Empty, Money, Notice, OPEN_STAY, Skeleton } from '../ui'
import type { DetailPart, VerdictDetail } from './types'

export type AskedDetail = { structure: number; part: DetailPart }

// La liste derrière un montant de « Peut-on dépenser ? » : son total est le
// chiffre de la carte, au centime près. Chargée à l'ouverture seulement
// (`detail`, prop différée), sans toucher à l'adresse de la page.
export function DetailDialog({ asked, detail, onClose }: { asked: AskedDetail | null; detail?: VerdictDetail | null; onClose: () => void }) {
  const [state, setState] = useState<'loading' | 'ready' | 'failed'>('loading')

  useEffect(() => {
    if (!asked) return
    setState('loading')
    let current = true
    router.reload({
      only: ['detail'],
      data: { detail: asked.part, structure: asked.structure },
      preserveUrl: true,
      onSuccess: () => current && setState('ready'),
      onError: () => current && setState('failed'),
      onNetworkError: () => {
        if (current) setState('failed')
      },
    })
    return () => {
      current = false
    }
  }, [asked])

  const shown = state === 'ready' ? detail : null
  return (
    <Dialog open={asked !== null} onClose={onClose} wide over={shown?.over} title={shown?.title ?? 'Le détail'} dirty={false}>
      {shown ? <Lines detail={shown} /> : state === 'loading' ? <Skeleton /> : <Notice tone="no">La liste n’a pas pu se charger. Ferme et réessaie.</Notice>}
    </Dialog>
  )
}

function Lines({ detail }: { detail: VerdictDetail }) {
  return (
    <div className="ui-vd">
      <p className="ui-vd-i">{detail.intro}</p>
      {detail.groups.length === 0 ? (
        <Empty>Rien dans cette liste.</Empty>
      ) : (
        detail.groups.map((group) => (
          <section className="ui-vd-g" key={group.label}>
            <header>
              <h3>{group.url ? <a href={group.url}>{group.label}</a> : group.label}</h3>
              <Money cents={group.totalCents} strong />
            </header>
            {group.warning && <p className="ui-vd-w">{group.warning}</p>}
            <ul>
              {group.rows.map((row) => (
                <li key={row.key}>
                  <span className="ui-vd-m">
                    {row.url ? (
                      <a href={row.url} {...(row.stay ? OPEN_STAY : {})}>
                        {row.label}
                      </a>
                    ) : (
                      <b>{row.label}</b>
                    )}
                    {row.sub && <small>{row.sub}</small>}
                    {row.badge && <Badge tone="yellow">{row.badge}</Badge>}
                  </span>
                  <span className="ui-vd-d">
                    <small>{detail.whenLabel}</small>
                    {row.when}
                  </span>
                  <Money cents={row.amountCents} />
                </li>
              ))}
            </ul>
          </section>
        ))
      )}
      <p className="ui-vd-total">
        <span>Total</span>
        <Money cents={detail.totalCents} strong />
      </p>
      {detail.link && (
        <p>
          <a className="ui-card-link" href={detail.link.url}>
            {detail.link.label}
          </a>
        </p>
      )}
    </div>
  )
}
