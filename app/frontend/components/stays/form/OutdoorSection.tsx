// Dehors, nuit par nuit : les campeurs (des PERSONNES, pas des tentes), les
// vans et les hamacs qu'on loue. Et les draps, une fois par lit.
import { formatCents } from '../../../utils/money'
import { dayLabel } from '../../../utils/month'
import { plural } from '../../../utils/plural'
import { Button, CheckboxField, TextField } from '../../ui'
import { nightsOf, setCell, shortDate } from './model'
import { Grid, NoDates, Section } from './Section'
import type { Part, Rates } from './types'

type Kind = { row: number; label: string; hint: string; max: number }

export function OutdoorSection({ values, set, rates }: Pick<Part, 'values' | 'set'> & { rates: Rates }) {
  const nights = nightsOf(values)
  const price = (cents: number | null, per: string) => (cents === null ? per : `${formatCents(cents)} ${per}`)
  const kinds: Kind[] = [
    { row: 0, label: 'Campeurs', hint: price(rates.tente, 'par personne et par nuit'), max: 50 },
    { row: 1, label: 'Vans', hint: price(rates.van, 'par véhicule et par nuit'), max: 20 },
    { row: 2, label: 'Hamacs simples', hint: price(rates.hamacSimple, 'la nuit'), max: 10 },
    { row: 3, label: 'Hamacs doubles', hint: price(rates.hamacDouble, 'la nuit'), max: 10 },
  ]
  const peak = (row: number) => Math.max(0, ...nights.map((_, index) => Number(values.nights[row][index]) || 0))
  const summary = [
    [peak(0), 'campeur'],
    [peak(1), 'van'],
    [peak(2) + peak(3), 'hamac'],
  ]
    .filter(([count]) => Number(count) > 0)
    .map(([count, word]) => plural(Number(count), String(word)))
    .join(', ')
  const setRow = (row: number, counts: string[]) => set({ nights: values.nights.map((other, index) => (index === row ? counts : other)) })

  return (
    <Section icon="tent" title="Tentes, vans et hamacs" summary={summary}>
      {nights.length === 0 ? (
        <NoDates what="les nuits dehors" />
      ) : (
        <Grid
          label="Dehors, chaque nuit"
          columns={nights.map((night, index) => ({ key: night, title: `Nuit ${index + 1}`, date: shortDate(night) }))}
          rows={kinds.map(({ row, label, hint, max }) => {
            const first = values.nights[row].find((count) => Number(count) > 0)
            return {
              key: label,
              head: (
                <>
                  {label}
                  <small>{hint}</small>
                  {nights.length > 1 && first && (
                    <Button small variant="ghost" aria-label={`${label}, ${first} chaque nuit`} onClick={() => setRow(row, nights.map(() => first))}>
                      {first} chaque nuit
                    </Button>
                  )}
                </>
              ),
              cell: (index) => (
                <input
                  type="number"
                  className="ui-input"
                  min={0}
                  max={max}
                  inputMode="numeric"
                  placeholder="0"
                  aria-label={`${label}, nuit du ${dayLabel(nights[index]).toLowerCase()}`}
                  value={Number(values.nights[row][index]) > 0 ? values.nights[row][index] : ''}
                  onChange={({ target }) => setRow(row, setCell(values.nights[row], index, target.value))}
                />
              ),
            }
          })}
        />
      )}
    </Section>
  )
}

export function LinenSection({ values, set, rates }: Pick<Part, 'values' | 'set'> & { rates: Rates }) {
  const beds = (Number(values.linenSingle) || 0) + (Number(values.linenDouble) || 0)
  const price = (cents: number | null) => (cents === null ? undefined : `${formatCents(cents)} par lit`)
  return (
    <Section icon="linen" title="Draps" summary={beds > 0 ? `${plural(beds, 'lit')}${values.linenIncluded ? ', compris' : ''}` : ''}>
      <p className="ui-hint">Lits faits à l’arrivée, comptés une fois par lit quelle que soit la durée.</p>
      <div className="ui-form-row">
        <TextField label="Lits simples" type="number" min={0} max={30} inputMode="numeric" hint={price(rates.linenSingle)} value={values.linenSingle} onChange={({ target }) => set({ linenSingle: target.value })} />
        <TextField label="Lits doubles" type="number" min={0} max={30} inputMode="numeric" hint={price(rates.linenDouble)} value={values.linenDouble} onChange={({ target }) => set({ linenDouble: target.value })} />
      </div>
      <CheckboxField label="Compris dans le prix, rien à payer pour les draps" checked={values.linenIncluded} onChange={({ target }) => set({ linenIncluded: target.checked })} />
    </Section>
  )
}
