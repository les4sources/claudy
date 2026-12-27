// Quelles entrées d'une barre passent dans « Plus » : depuis la fin, juste ce
// qu'il faut pour que le reste tienne sur une ligne. L'entrée où l'on se trouve
// reste toujours visible.
export function overflowing({
  widths,
  current,
  room,
  more,
  gap,
}: {
  widths: number[]
  current: number
  room: number
  // Largeur du bouton « Plus ».
  more: number
  gap: number
}): number[] {
  const total = (kept: number[]) => kept.reduce((sum, width) => sum + width + gap, -gap)
  if (total(widths) <= room + 1) return []

  const hidden: number[] = []
  const kept = widths.map((_, index) => index)
  for (let index = widths.length - 1; index >= 0; index -= 1) {
    if (total([...kept.map((rank) => widths[rank]), more]) <= room + 1) break
    if (index === current) continue
    kept.splice(kept.indexOf(index), 1)
    hidden.unshift(index)
  }
  return hidden
}
