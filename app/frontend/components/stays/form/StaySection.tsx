// Quand, combien, et pour quelle occasion.
import { ChoiceField, DateRangeField, TextField } from '../../ui'
import { plural } from '../../../utils/plural'
import { Block } from './Block'
import { daysOf, nightsOf, withArrival, withDates } from './model'
import type { Part, Values } from './types'

export function StaySection({ values, set, errors, options, onArrival }: Part & { onArrival?: (date: string) => void }) {
  const nights = nightsOf(values).length
  const text = (field: 'arrivalTime' | 'departureTime' | 'adults' | 'children' | 'dogsCount') => ({
    value: values[field],
    onChange: (event: { target: { value: string } }) => set({ [field]: event.target.value } as Partial<Values>),
  })
  const number = { type: 'number', min: 0, inputMode: 'numeric' } as const
  return (
    <Block title="Séjour" badge={nights > 0 ? plural(nights, 'nuit') : daysOf(values).length === 1 ? 'À la journée' : undefined}>
      <div className="ui-form">
        <div className="ui-form-row ui-sf-dates">
          <DateRangeField
            from={values.arrivalDate}
            to={values.departureDate}
            error={errors.departureDate}
            onFrom={(date) => {
              set(withArrival(values, date))
              onArrival?.(date)
            }}
            onTo={(departureDate) => set(withDates(values, { arrivalDate: values.arrivalDate, departureDate }))}
            onClear={() => set({ arrivalDate: '', departureDate: '' })}
          />
          <TextField label="Heure d’arrivée" placeholder="16h" {...text('arrivalTime')} />
          <TextField label="Heure de départ" placeholder="12h" {...text('departureTime')} />
        </div>
        <div className="ui-form-row ui-sf-people">
          <TextField label="Adultes" {...number} {...text('adults')} />
          <TextField label="Enfants" {...number} {...text('children')} />
          <TextField label="Chiens" {...number} {...text('dogsCount')} />
        </div>
        <ChoiceField label="Catégorie" options={[{ value: '', label: 'Aucune' }, ...options.categories]} value={values.category} onChange={(category) => set({ category })} />
      </div>
    </Block>
  )
}
