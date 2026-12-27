import { useCallback, useEffect, useRef, useState } from 'react'

import { initialState, ReliefEngine, type ReliefOptions, type ReliefState } from '../../../utils/map_relief_engine'

export type ReliefView = { state: ReliefState; act: (gesture: (relief: ReliefEngine) => void) => void }

// Le moteur 3D vit à côté de React : il démarre avec l'écran, publie son état à
// chaque changement, et s'arrête avec lui.
export function useReliefEngine(options: ReliefOptions) {
  const viewport = useRef<HTMLDivElement>(null)
  const engine = useRef<ReliefEngine | null>(null)
  const [state, setState] = useState(() => initialState(options))

  useEffect(() => {
    if (!viewport.current) return
    const started = new ReliefEngine(viewport.current, options, setState)
    engine.current = started
    void started.start()
    return () => {
      engine.current = null
      started.destroy()
    }
    // Le relief ne se recrée pas en cours de visite.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const act = useCallback<ReliefView['act']>((gesture) => {
    if (engine.current) gesture(engine.current)
  }, [])

  return { viewport, state, act }
}
