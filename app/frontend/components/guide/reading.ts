import { useEffect, useState } from 'react'

// Le menu d'une section suit la lecture : l'ancre du dernier titre passé sous
// le haut de l'écran.
export function useReading(anchors: string[]): string | null {
  const [reading, setReading] = useState<string | null>(anchors[0] ?? null)
  const key = anchors.join(' ')

  useEffect(() => {
    const ids = key ? key.split(' ') : []
    let frame = 0
    const look = () => {
      frame = 0
      const line = Math.min(160, window.innerHeight / 3)
      const passed = ids.filter((id) => (document.getElementById(id)?.getBoundingClientRect().top ?? Infinity) <= line)
      // Tout en bas de la page, le dernier chapitre court n'atteint jamais la ligne.
      const root = document.scrollingElement
      const bottom = root && root.scrollTop > 0 && root.scrollTop + window.innerHeight >= root.scrollHeight - 4
      setReading((bottom ? ids[ids.length - 1] : passed[passed.length - 1]) ?? ids[0] ?? null)
    }
    const onScroll = () => {
      frame ||= requestAnimationFrame(look)
    }
    // `capture` : la page défile dans la fenêtre ou dans un conteneur.
    document.addEventListener('scroll', onScroll, { passive: true, capture: true })
    look()
    return () => {
      document.removeEventListener('scroll', onScroll, { capture: true })
      cancelAnimationFrame(frame)
    }
  }, [key])

  return reading
}
