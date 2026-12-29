// Les champs d'UNE prestation, communs à la saisie (un bloc par prestation) et à
// la modification d'une ligne : un seul gabarit, les deux restent alignés. Avec
// des `days`, la grille jours × services remplace Moment et Date.
import { formatCents } from '../../utils/money'
import { shortName } from '../../utils/short_name'
import { Button, ChoiceField, DateField, MoneyField, SearchableSelect, TextArea, TextField } from '../ui'
import { cellKey, estimate, fill, momentsFor, type FillMode, type Prestation, type Rates } from './prestation'
import type { Day, OrderFormData } from './types'

export function PrestationFields({
  value,
  onChange,
  days,
  rates,
  options,
  error,
}: {
  value: Prestation
  onChange: (patch: Partial<Prestation>) => void
  days: Day[]
  rates: Rates
  options: OrderFormData['options']
  error: (field: string) => string | undefined
}) {
  const rate = options.kinds.find((kind) => kind.value === value.kind)?.rateCents
  const people = options.people.map((person) => ({ name: person.label }))
  return (
    <div className="ui-form">
      <ChoiceField label="Type" options={options.kinds} value={value.kind} error={error('kind')} onChange={(kind) => onChange({ kind })} />
      {days.length > 0 ? (
        <Grid value={value} days={days} rates={rates} onChange={(cells) => onChange({ cells })} />
      ) : (
        <div className="ui-form-row">
          <DateField label="Date" value={value.date} error={error('date')} onChange={(event) => onChange({ date: event.target.value })} />
          {value.kind !== 'petit_dejeuner' && <SearchableSelect label="Moment" options={options.moments.filter((moment) => moment.value !== 'matin')} value={value.moment} clearable placeholder="Midi, soir ou goûter" error={error('moment')} onChange={(moment) => onChange({ moment })} />}
        </div>
      )}
      <div className="ui-form-row">
        <TextField label="Convives" type="number" min={1} inputMode="numeric" value={value.people} error={error('people')} onChange={(event) => onChange({ people: event.target.value })} />
        <MoneyField
          label="Prix par personne"
          value={value.unitPrice}
          error={error('unitPrice')}
          hint={rate ? `Laisse vide pour appliquer le barème : ${formatCents(rate)}.` : 'Laisse vide pour appliquer le tarif du barème.'}
          onChange={(event) => onChange({ unitPrice: event.target.value })}
        />
        <SearchableSelect
          label="S’en charge"
          options={options.people.map((person) => ({ value: person.value, label: shortName({ name: person.label }, people) }))}
          value={value.responsibleHumanId}
          clearable
          placeholder="Personne pour l’instant"
          onChange={(responsibleHumanId) => onChange({ responsibleHumanId })}
        />
      </div>
      <TextArea label="Précisions" rows={2} placeholder="Intolérances, menu souhaité…" value={value.notes} onChange={(event) => onChange({ notes: event.target.value })} />
      <ChoiceField label="Où en est le client" options={options.statuses} value={value.status} onChange={(status) => onChange({ status })} />
    </div>
  )
}

const FILLS: { mode: FillMode; label: string }[] = [
  { mode: 'all', label: 'Tout' },
  { mode: 'midi', label: 'Midis' },
  { mode: 'soir', label: 'Soirs' },
  { mode: 'none', label: 'Rien' },
]

// Une case cochée = une ligne, que la cuisine accepte ou refuse seule.
function Grid({ value, days, rates, onChange }: { value: Prestation; days: Day[]; rates: Rates; onChange: (cells: string[]) => void }) {
  const { services, cents } = estimate(value, days, rates)
  const people = parseInt(value.people, 10) || 0
  const toggle = (key: string) => onChange(value.cells.includes(key) ? value.cells.filter((cell) => cell !== key) : [...value.cells, key])
  return (
    <div role="group" aria-label="Services à préparer">
      <div className="ui-kt-gridh">
        <span className="ui-label">Services à préparer</span>
        <div>
          {FILLS.filter((item) => value.kind !== 'petit_dejeuner' || item.mode === 'all' || item.mode === 'none').map((item) => (
            <Button key={item.mode} small onClick={() => onChange(fill(value, days, item.mode))}>
              {item.label}
            </Button>
          ))}
        </div>
      </div>
      <div className="ui-kt-grid">
        <table>
          <thead>
            <tr>
              <td />
              {days.map((day) => (
                <th key={day.date} scope="col">
                  <b>{day.weekday}</b>
                  {day.short}
                  {day.edge && <small>{day.edge}</small>}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {momentsFor(value.kind).map((moment) => (
              <tr key={moment.value}>
                <th scope="row">{moment.label}</th>
                {days.map((day) => (
                  <td key={day.date}>
                    <label>
                      <input
                        type="checkbox"
                        aria-label={`${moment.label} du ${day.label}`}
                        checked={value.cells.includes(cellKey(day.date, moment.value))}
                        onChange={() => toggle(cellKey(day.date, moment.value))}
                      />
                    </label>
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="ui-hint" aria-live="polite">
        {services === 0
          ? 'Aucun service coché.'
          : `${services} service${services > 1 ? 's' : ''} · ${people} convive${people > 1 ? 's' : ''} · ${formatCents(cents)}`}
      </p>
      {value.kind === 'repas' && <p className="ui-hint">Une journée complète (midi, goûter et soir) passe au prix de la formule trio.</p>}
    </div>
  )
}
