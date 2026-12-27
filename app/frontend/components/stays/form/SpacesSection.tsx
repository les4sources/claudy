// Les salles et la cuisine pro, jour par jour, départ compris. Sans dates de
// séjour (une salle seule), on note l'espace, son jour et sa période.
import { dayLabel } from '../../../utils/month'
import { plural } from '../../../utils/plural'
import { Button, DateField, IconButton, SearchableSelect, TextArea } from '../../ui'
import { daysOf, isOutside, nextPeriod, PERIODS, setCell, shortDate, spaceSummary } from './model'
import { Grid, Section } from './Section'
import type { Hall, Part } from './types'

export function SpacesSection({ values, set, errors, options }: Part) {
  const days = daysOf(values)
  const setRow = (row: number, periods: string[]) => set({ spaces: values.spaces.map((other, index) => (index === row ? periods : other)) })
  const summaries = options.spaces.map((space, row) => ({ ...space, text: spaceSummary(values.spaces[row], days) })).filter(({ text }) => text)
  const summary = [...summaries.map(({ label }) => label), ...(values.halls.length > 0 ? [plural(values.halls.length, 'espace')] : [])].join(', ')
  const edge = (index: number) => (days.length === 1 ? 'arrivée et départ' : index === 0 ? 'arrivée' : index === days.length - 1 ? 'départ' : undefined)

  return (
    <Section icon="home" title="Salles et cuisine" summary={summary} failed={values.halls.some((_, index) => errors[`halls.${index}`])}>
      {days.length > 0 && (
        <>
          <p className="ui-hint">Clique une case pour passer de la journée à la demi-journée, à la soirée, puis aux deux. Tarifs de semaine, plus élevés le week-end.</p>
          <Grid
            label="Espaces de chaque jour"
            columns={days.map((day, index) => ({ key: day, title: `Jour ${index + 1}`, date: shortDate(day), note: edge(index) }))}
            rows={options.spaces.map((space, row) => {
              const periods = values.spaces[row]
              const any = days.some((_, index) => periods[index])
              return {
                key: space.value,
                head: (
                  <>
                    {space.label}
                    <small>{space.hint}</small>
                    <span className="ui-sf-rowact">
                      <Button small variant="ghost" aria-label={`${space.label}, tous les jours`} onClick={() => setRow(row, days.map((_, index) => periods[index] || 'journee'))}>
                        Tous les jours
                      </Button>
                      {any && (
                        <Button small variant="ghost" aria-label={`${space.label}, effacer`} onClick={() => setRow(row, days.map(() => ''))}>
                          Effacer
                        </Button>
                      )}
                    </span>
                  </>
                ),
                cell: (index) => {
                  const period = PERIODS.find(({ value }) => value === periods[index])
                  return (
                    <button
                      type="button"
                      className="ui-sf-cell is-wide"
                      data-period={period?.value}
                      aria-label={`${space.label}, ${dayLabel(days[index]).toLowerCase()} : ${period?.label.toLowerCase() ?? 'libre'}`}
                      onClick={() => setRow(row, setCell(periods, index, nextPeriod(periods[index] ?? '')))}
                    >
                      {period?.short}
                    </button>
                  )
                },
              }
            })}
          />
          {summaries.length > 0 && (
            <ul className="ui-sf-said" aria-live="polite">
              {summaries.map(({ value, label, text }) => (
                <li key={value}>
                  <b>{label}</b> : {text}
                </li>
              ))}
            </ul>
          )}
        </>
      )}
      <Halls values={values} set={set} errors={errors} options={options} dated={days.length > 0} />
      <TextArea label="Précisions" rows={2} placeholder="Installation, matériel, horaires…" value={values.spacesNote} onChange={({ target }) => set({ spacesNote: target.value })} />
    </Section>
  )
}

function Halls({ values, set, errors, options, dated }: Part & { dated: boolean }) {
  if (dated && values.halls.length === 0) return null
  const change = (index: number, patch: Partial<Hall>) => set({ halls: values.halls.map((hall, other) => (other === index ? { ...hall, ...patch } : hall)) })
  return (
    <>
      {!dated && <p className="ui-hint">Sans dates de séjour, note chaque espace avec son jour. Avec des dates, tu les choisis dans une grille.</p>}
      {values.halls.map((hall, index) => (
        <div key={index} className="ui-sf-line">
          <SearchableSelect label="Espace" options={options.spaces} value={hall.kind} placeholder="Choisir…" error={errors[`halls.${index}`]} onChange={(kind) => change(index, { kind })} />
          <DateField label="Date" value={hall.date} hint={isOutside(hall.date, values) ? 'Hors des dates du séjour.' : undefined} onChange={({ target }) => change(index, { date: target.value })} />
          <SearchableSelect label="Période" options={PERIODS} value={hall.period} placeholder="Choisir…" onChange={(period) => change(index, { period })} />
          <IconButton icon="trash" label="Retirer cet espace" onClick={() => set({ halls: values.halls.filter((_, other) => other !== index) })} />
        </div>
      ))}
      {!dated && (
        <div>
          <Button small icon="plus" onClick={() => set({ halls: [...values.halls, { kind: '', date: '', period: 'journee' }] })}>
            Ajouter un espace
          </Button>
        </div>
      )}
    </>
  )
}
