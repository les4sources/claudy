import { useLayoutEffect, useRef } from 'react'

// Une rangée qui défile de côté (pastilles, onglets) s'ouvre sur le choix en
// cours, centré, et y revient quand il change.
export function useCurrentInView(current: string | undefined | null) {
  const row = useRef<HTMLElement>(null)
  useLayoutEffect(() => {
    const box = row.current
    const item = box?.querySelector<HTMLElement>('[aria-current="page"]')
    if (box && item) box.scrollLeft = item.offsetLeft - (box.clientWidth - item.offsetWidth) / 2
  }, [current])
  return row
}
