import { useCallback, useEffect, useRef, useState } from 'react'

import { initialState, MapEngine, type MapOptions } from '../../../utils/map_engine'
import type { MapView } from './types'

// Le moteur Leaflet vit à côté de React : il démarre avec l'écran, publie son
// état à chaque changement, et s'arrête avec lui.
export function useMapEngine(options: MapOptions) {
  const root = useRef<HTMLDivElement>(null)
  const canvas = useRef<HTMLDivElement>(null)
  const engine = useRef<MapEngine | null>(null)
  const [state, setState] = useState(() => initialState(options))

  useEffect(() => {
    if (!root.current || !canvas.current) return
    const started = new MapEngine(root.current, canvas.current, options, setState)
    engine.current = started
    // Les fiches encore remplies par Rails appellent la carte par le contrôleur
    // Stimulus `map`, qui la trouve ici.
    Object.assign(root.current, { mapEngine: started })
    started.start()
    return () => {
      engine.current = null
      started.destroy()
    }
    // La carte ne se recrée pas : un autre fond de carte recharge la page.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const act = useCallback<MapView['act']>((gesture) => {
    if (engine.current) gesture(engine.current)
  }, [])

  return { root, canvas, state, act }
}
