import { useEffect, useLayoutEffect, useRef, useState, type RefObject } from 'react'

import type { Jump } from './store'

const near = (element: HTMLElement) => element.scrollHeight - element.scrollTop - element.clientHeight < 90

// Le défilement d'une conversation ou d'un fil : on reste en bas tant qu'on y
// est, on ne bouge pas quand on lit plus haut, et une page plus ancienne
// s'ajoute sans faire sauter la lecture. `far` : on est remonté loin.
export function useLog(body: RefObject<HTMLElement | null>, jump: Jump, ids: number[], scope: string, onTop?: () => void) {
  const stick = useRef(true)
  const past = useRef({ n: -1, first: 0, height: 0, scope: '' })
  const [far, setFar] = useState(false)
  // Le dernier message vu quand on était en bas : le reste est « nouveau ».
  const seen = useRef(0)
  const [, settle] = useState(0)
  const last = ids[ids.length - 1] ?? 0

  useLayoutEffect(() => {
    const element = body.current
    if (!element) return
    const first = ids.find((id) => id > 0) ?? 0
    const before = past.current
    if (jump.n !== before.n || scope !== before.scope) {
      const line = jump.to === 'new' ? element.querySelector<HTMLElement>('[data-new]') : jump.to === 'end' ? null : element.querySelector<HTMLElement>(`[data-id="${jump.to}"]`)
      if (line) {
        const offset = line.getBoundingClientRect().top - element.getBoundingClientRect().top + element.scrollTop
        element.scrollTop = Math.max(0, offset - (jump.to === 'new' ? 90 : (element.clientHeight - line.offsetHeight) / 2))
      } else element.scrollTop = element.scrollHeight
      stick.current = near(element)
      seen.current = last
    } else if (before.first && first < before.first) element.scrollTop += element.scrollHeight - before.height
    else if (stick.current) element.scrollTop = element.scrollHeight
    if (stick.current) seen.current = last
    past.current = { n: jump.n, first, height: element.scrollHeight, scope }
  })

  useEffect(() => {
    const element = body.current
    if (!element || typeof ResizeObserver === 'undefined') return
    const watch = new ResizeObserver(() => {
      if (stick.current) element.scrollTop = element.scrollHeight
      past.current.height = element.scrollHeight
    })
    watch.observe(element)
    if (element.firstElementChild) watch.observe(element.firstElementChild)
    return () => watch.disconnect()
  }, [body, scope])

  const onScroll = () => {
    const element = body.current!
    const was = stick.current
    stick.current = near(element)
    if (stick.current) seen.current = last
    if (was !== stick.current) settle((count) => count + 1)
    setFar(element.scrollHeight - element.scrollTop - element.clientHeight > 600)
    if (element.scrollTop < 300) onTop?.()
  }
  const toEnd = () => {
    const element = body.current!
    element.scrollTop = element.scrollHeight
  }
  return { onScroll, toEnd, far, seen: seen.current, stuck: stick.current }
}
