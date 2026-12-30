// LA SURPRISE DES CUISINIERS (Michael, 2026-12-30) : on enregistre une nouvelle
// session de batch cooking, et toute la tablée servie ce jour-là chante merci à
// ceux qui ont cuisiné. Plein écran, par-dessus la coquille, jusqu'à « De rien ! »
// (ou la croix, ou Échap). Une fois par session : revenir en arrière ne la
// rejoue pas (`seen.ts`).
import { useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'

import { Icon } from '../../ui'
import { setBanquet, thanksTo, type Guests } from './scene'
import { CUE, playSong } from './song'

const LEAVE_MS = 550

export default function Banquet({ cooks, guests, onClose }: Guests & { onClose: () => void }) {
  const overlay = useRef<HTMLDivElement>(null)
  const scene = useRef<HTMLDivElement>(null)
  const answer = useRef<HTMLButtonElement>(null)
  const [ready, setReady] = useState(false)
  const [leaving, setLeaving] = useState(false)
  const stopSong = useRef<() => void>(() => undefined)
  const close = useRef(onClose)
  close.current = onClose

  useEffect(() => {
    const root = scene.current
    if (!root) return
    const still = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false
    let gone = false
    let frame = 0
    let start: number | null = null
    const time = () => (still ? CUE.shout + 1.3 : start === null ? 0 : (performance.now() - start) / 1000)
    let render = setBanquet(root, { cooks, guests }, CUE, time)
    const draw = () => {
      const t = time()
      render(t)
      if (t >= CUE.shout) setReady(true)
    }
    const loop = () => {
      draw()
      frame = requestAnimationFrame(loop)
    }
    const resize = () => {
      render = setBanquet(root, { cooks, guests }, CUE, time)
      draw()
    }
    window.addEventListener('resize', resize)
    draw()
    if (!still) {
      void playSong(() => gone).then((stop) => {
        if (gone) return stop()
        stopSong.current = stop
        start = performance.now()
        loop()
      })
    }
    return () => {
      gone = true
      cancelAnimationFrame(frame)
      window.removeEventListener('resize', resize)
      stopSong.current()
    }
  }, [cooks, guests])

  // Le reste de la page se tait pendant le banquet, puis reprend la main.
  useEffect(() => {
    const page = document.getElementById('app')
    const before = document.activeElement
    page?.setAttribute('inert', '')
    overlay.current?.focus()
    const onKey = (event: KeyboardEvent) => event.key === 'Escape' && setLeaving(true)
    window.addEventListener('keydown', onKey)
    return () => {
      window.removeEventListener('keydown', onKey)
      page?.removeAttribute('inert')
      if (before instanceof HTMLElement) before.focus({ preventScroll: true })
    }
  }, [])

  useEffect(() => {
    if (ready) answer.current?.focus({ preventScroll: true })
  }, [ready])

  useEffect(() => {
    if (!leaving) return
    stopSong.current()
    const timer = window.setTimeout(() => close.current(), LEAVE_MS)
    return () => window.clearTimeout(timer)
  }, [leaving])

  return createPortal(
    <div ref={overlay} className={`bq${leaving ? ' is-leaving' : ''}`} role="dialog" aria-modal="true" aria-label={thanksTo(cooks)} tabIndex={-1}>
      <div ref={scene} className="bq-scene" aria-hidden="true" />
      <button type="button" className="bq-x" aria-label="Fermer" onClick={() => setLeaving(true)}>
        <Icon name="x" />
      </button>
      {ready && (
        <button ref={answer} type="button" className="bq-ok" onClick={() => setLeaving(true)}>
          De rien !
        </button>
      )}
    </div>,
    document.body,
  )
}
