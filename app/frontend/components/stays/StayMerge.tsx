// Le mode fusion de l'agenda : on touche les bandes au lieu d'ouvrir leur fiche,
// d'un mois à l'autre, puis on fusionne ce qui est choisi. La fiche client, elle,
// coche ses séjours et ouvre la même fenêtre (`StayMergeDialog`).
import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react'

import { Button, SelectionBar } from '../ui'
import { StayMergeDialog, type MergeUrls } from './StayMergeDialog'

export type PickedStay = { id: number; label: string | null; dates: string | null }

type MergeState = { active: boolean; picked: PickedStay[]; start: () => void; toggle: (stay: PickedStay) => void }

const Context = createContext<MergeState>({ active: false, picked: [], start: () => {}, toggle: () => {} })
export const useStayMerge = () => useContext(Context)

export function StayMerge({ urls, children }: { urls: MergeUrls | null; children: ReactNode }) {
  const [active, setActive] = useState(false)
  const [picked, setPicked] = useState<PickedStay[]>([])
  const [open, setOpen] = useState(false)

  const quit = () => {
    setActive(false)
    setPicked([])
    setOpen(false)
  }

  // Échap quitte le mode ; la fenêtre ouverte garde le sien.
  useEffect(() => {
    if (!active || open) return
    const leave = (event: KeyboardEvent) => event.key === 'Escape' && quit()
    window.addEventListener('keydown', leave)
    return () => window.removeEventListener('keydown', leave)
  }, [active, open])

  const state = useMemo<MergeState>(
    () => ({
      active,
      picked,
      start: () => setActive(true),
      toggle: (stay) => setPicked((all) => (all.some((one) => one.id === stay.id) ? all.filter((one) => one.id !== stay.id) : [...all, stay])),
    }),
    [active, picked],
  )

  return (
    <Context.Provider value={state}>
      {children}
      {active && urls && (
        <SelectionBar
          items={picked.map((stay) => ({ id: stay.id, label: [stay.label, stay.dates].filter(Boolean).join(' · ') || `Séjour #${stay.id}` }))}
          onRemove={(id) => setPicked((all) => all.filter((stay) => stay.id !== id))}
          onClear={quit}
          clearLabel="Quitter la fusion"
          hint="Touche les séjours à fusionner, dans ce mois ou un autre."
        >
          <Button small variant="primary" disabled={picked.length < 2} onClick={() => setOpen(true)}>
            {mergeLabel(picked.length)}
          </Button>
        </SelectionBar>
      )}
      {urls && <StayMergeDialog urls={urls} stayIds={picked.map((stay) => stay.id)} open={open} onClose={() => setOpen(false)} onMerged={quit} />}
    </Context.Provider>
  )
}

export function StayMergeToggle() {
  const { active, start } = useStayMerge()
  if (active) return null
  return (
    <div className="ui-ag-merge">
      <Button small icon="swap" onClick={start}>
        Fusionner des séjours
      </Button>
    </div>
  )
}

export const mergeLabel = (count: number) => (count < 2 ? 'Choisis au moins 2 séjours' : `Fusionner ${count} séjours`)
