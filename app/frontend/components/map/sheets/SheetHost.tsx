import { useCallback, useEffect, useMemo, useRef, useState } from 'react'

import { Button, Notice, Skeleton } from '../../ui'
import type { MapView } from '../shell/types'
import { explain, request, type Method } from './api'
import { BioindicatorSheet } from './BioindicatorSheet'
import { CommentNewSheet, CommentSheet } from './CommentSheets'
import { SheetProvider } from './context'
import { FeatureSheet } from './FeatureSheet'
import { ObservationSheet } from './ObservationSheet'
import { SheetFrame } from './parts'
import { PlantSheet } from './PlantSheet'
import type { Answer, Sheet } from './types'
import { VenueSheet } from './VenueSheet'

type Shown = { nonce: number; sheet: Sheet | null; message: string | null; error: string | null }

// La fiche à droite de la carte. Le moteur dit laquelle (`state.sheet`), Rails la
// donne en JSON (`Maps::Sheets`), et chaque geste rend la fiche à jour avec ce
// que la carte doit refaire.
export function SheetHost(view: MapView) {
  const { state, act } = view
  const url = state.sheet?.url ?? null
  const nonce = state.sheet?.nonce ?? 0
  const [shown, setShown] = useState<Shown | null>(null)
  const [retry, setRetry] = useState(0)
  const current = useRef(nonce)
  current.current = url ? nonce : 0

  useEffect(() => {
    if (!url) return setShown(null)
    let stale = false
    request<Answer>(url)
      .then(({ ok, body }) => {
        if (stale) return
        const sheet = ok ? (body.sheet ?? null) : null
        setShown({ nonce, sheet, message: null, error: sheet ? null : (body.errors?.[0] ?? 'Cette fiche n’existe plus.') })
      })
      .catch((error) => stale || setShown({ nonce, sheet: null, message: null, error: explain(error) }))
    return () => {
      stale = true
    }
  }, [url, nonce, retry])

  // Un geste à la fois : deux réponses croisées montreraient une fiche en retard.
  const queue = useRef<Promise<unknown>>(Promise.resolve())
  const send = useCallback(
    (target: string, method: Method, data?: object | FormData) => {
      const opened = current.current
      const answer = queue.current.then(async () => {
        const { ok, body } = await request<Answer>(target, method, data)
        if (ok) {
          const { event } = body
          if (current.current === opened) {
            if (body.sheet) setShown({ nonce: opened, sheet: body.sheet, message: body.notice ?? null, error: null })
            if (event) act((map) => map.onSheetEvent(event))
          } else if (event && 'layerId' in event) {
            // Une autre fiche s'est ouverte entre-temps : la carte se met à jour, pas elle.
            act((map) => void map.loadLayer(event.layerId))
          }
        }
        return { ...body, ok }
      })
      queue.current = answer.catch(() => undefined)
      return answer
    },
    [act],
  )

  const context = useMemo(() => ({ view, message: shown?.message ?? null, send }), [view, shown, send])
  if (!url) return null

  // La fiche précédente reste à l'écran pendant que la suivante arrive.
  return (
    <SheetProvider value={context}>
      <div className="ui-ms-host" aria-busy={shown?.nonce !== nonce}>
        {shown?.sheet ? (
          <Body key={`${shown.nonce}-${shown.sheet.kind}-${'id' in shown.sheet ? shown.sheet.id : 'new'}`} sheet={shown.sheet} />
        ) : (
          <SheetFrame over="La carte" title={shown?.error ? 'Fiche introuvable' : 'Un instant…'}>
            {shown?.error ? (
              <Notice tone="no" action={<Button small onClick={() => setRetry(retry + 1)}>Réessayer</Button>}>
                {shown.error}
              </Notice>
            ) : (
              <Skeleton lines={6} label="Chargement de la fiche" />
            )}
          </SheetFrame>
        )}
      </div>
    </SheetProvider>
  )
}

function Body({ sheet }: { sheet: Sheet }) {
  switch (sheet.kind) {
    case 'feature':
      return <FeatureSheet sheet={sheet} />
    case 'plant':
      return <PlantSheet sheet={sheet} />
    case 'commentNew':
      return <CommentNewSheet sheet={sheet} />
    case 'comment':
      return <CommentSheet sheet={sheet} />
    case 'observation':
      return <ObservationSheet sheet={sheet} />
    case 'bioindicator':
      return <BioindicatorSheet sheet={sheet} />
    case 'venue':
      return <VenueSheet sheet={sheet} />
  }
}
