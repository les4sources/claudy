// La fiche séjour dans son PANNEAU, sur n'importe quel écran, React ou Slim :
// le contrôleur Stimulus `stay-details` ouvre le <dialog>, et pose ici la fiche.
import { useCallback, useEffect, useState } from 'react'
import { createRoot } from 'react-dom/client'

import { Button, IconButton, Notice, Skeleton } from '../ui'
import { explain, fetchJson } from './sheet'
import { StaySheet } from './StaySheet'
import type { Sheet } from './types'

export function mountStaySheet(container: HTMLElement, url: string, onClose: () => void) {
  const root = createRoot(container)
  root.render(<StayPanel url={url} onClose={onClose} />)
  return () => root.unmount()
}

export function StayPanel({ url, onClose }: { url: string; onClose: () => void }) {
  const [sheet, setSheet] = useState<Sheet | null>(null)
  const [error, setError] = useState<string | null>(null)
  const load = useCallback(async () => {
    setError(null)
    try {
      const { status, body } = await fetchJson<{ sheet: Sheet | null }>(url)
      if (status < 400 && body.sheet) setSheet(body.sheet)
      else setError('Ce séjour n’a pas pu s’ouvrir.')
    } catch (problem) {
      setError(explain(problem))
    }
  }, [url])
  useEffect(() => void load(), [load])

  if (sheet) return <StaySheet initial={sheet} onClose={onClose} />
  return (
    <div className="ui-sd">
      <div className="ui-sd-head">
        <div className="ui-sd-top">
          <p className="ui-over ui-sd-over">Séjour</p>
          <div className="ui-sd-tools">
            <IconButton icon="x" label="Fermer" onClick={onClose} />
          </div>
        </div>
      </div>
      <div className="ui-sd-body ui-sd-wait">
        {error ? (
          <Notice
            tone="no"
            action={
              <Button small onClick={load}>
                Réessayer
              </Button>
            }
          >
            <p>{error}</p>
          </Notice>
        ) : (
          <Skeleton lines={8} label="Chargement de la fiche…" />
        )}
      </div>
    </div>
  )
}
