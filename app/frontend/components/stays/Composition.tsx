// Ce que contient un séjour, en six pictos à place fixe : allumé, c'est compris.
// Les colonnes restent alignées d'une ligne à l'autre (Michael, 2026-07-26).
import { Icon, type IconName } from '../ui'

export type Slot = 'lodging' | 'outdoor' | 'van' | 'hall' | 'kitchen' | 'activity'

const SLOTS: { slot: Slot; icon: IconName; label: string }[] = [
  { slot: 'lodging', icon: 'bed', label: 'Hébergement' },
  { slot: 'outdoor', icon: 'tent', label: 'Bivouac' },
  { slot: 'van', icon: 'van', label: 'Van' },
  { slot: 'hall', icon: 'room', label: 'Salle' },
  { slot: 'kitchen', icon: 'utensils', label: 'Cuisine' },
  { slot: 'activity', icon: 'compass', label: 'Activités' },
]

export function Composition({ slots }: { slots: Slot[] }) {
  const present = SLOTS.filter(({ slot }) => slots.includes(slot)).map(({ label }) => label)
  return (
    <span className="ui-sy-comp" role="img" aria-label={present.join(', ') || 'Rien encore'}>
      {SLOTS.map(({ slot, icon, label }) => {
        const on = slots.includes(slot)
        return (
          <span key={slot} className={on ? 'is-on' : undefined} title={on ? label : `Pas de ${label.toLowerCase()}`}>
            <Icon name={icon} size={18} />
          </span>
        )
      })}
    </span>
  )
}
