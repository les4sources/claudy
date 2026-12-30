// Ce qui s'ajoute au séjour ligne par ligne : activités, repas, terrasse.
import { formatCents } from '../../../utils/money'
import { plural } from '../../../utils/plural'
import { Button, ChoiceField, DateField, IconButton, SearchableSelect, Status, TextField } from '../../ui'
import { ACTIVITY_STATUSES, type ActivityStatus } from '../types'
import { daysOf, isOutside, shortDate } from './model'
import { Section } from './Section'
import type { Activity, Meal, Part, Terrace, Values } from './types'

const replace = <T,>(rows: T[], index: number, patch: Partial<T>) => rows.map((row, other) => (other === index ? { ...row, ...patch } : row))
const without = <T,>(rows: T[], index: number) => rows.filter((_, other) => other !== index)
const everyone = (values: Values) => String((Number(values.adults) || 0) + (Number(values.children) || 0) || '')
const OUTSIDE = 'Hors des dates du séjour.'
const people = { type: 'number', min: 1, inputMode: 'numeric' } as const

// L'accueil a déjà vu avec le porteur si c'est possible : l'activité, le jour et
// l'heure convenus, à confirmer ou confirmée (Michael, 2026-12-30). Une activité
// déjà enregistrée change de jour ou d'heure depuis la fiche du séjour.
export function ActivitiesSection({ values, set, errors, options }: Part) {
  const { activities } = values
  const change = (index: number, patch: Partial<Activity>) => set({ activities: replace(activities, index, patch) })
  const add = () =>
    set({
      activities: [
        ...activities,
        { availabilityId: '', experienceId: '', date: values.arrivalDate, startsAt: '', participants: everyone(values), status: 'pending', name: null, settled: false },
      ],
    })
  return (
    <Section icon="compass" title="Activités" summary={activities.length > 0 ? plural(activities.length, 'activité') : ''} failed={has(errors, 'activities.')}>
      {activities.map((activity, index) => {
        const outside = isOutside(activity.date, values) ? OUTSIDE : undefined
        const failure = (field: string) => errors[`activities.${index}.${field}`]
        return (
          <div key={index} className={activity.availabilityId ? 'ui-sf-line is-activity is-saved' : 'ui-sf-line is-activity'}>
            {activity.availabilityId ? (
              <p>
                <b>{activity.name}</b>
                <span>{`${shortDate(activity.date)} à ${activity.startsAt}`}</span>
                {outside && <small>{outside}</small>}
              </p>
            ) : (
              <>
                <SearchableSelect
                  label="Activité"
                  options={options.experiences}
                  value={activity.experienceId}
                  placeholder="Chercher une activité…"
                  error={failure('experience')}
                  onChange={(experienceId) => change(index, { experienceId })}
                />
                <DateField label="Jour" value={activity.date} error={failure('activityDate')} hint={outside} onChange={({ target }) => change(index, { date: target.value })} />
                <TextField label="Heure" placeholder="10h" value={activity.startsAt} error={failure('startsAt')} onChange={({ target }) => change(index, { startsAt: target.value })} />
              </>
            )}
            <TextField label="Participants" {...people} value={activity.participants} error={failure('participants')} onChange={({ target }) => change(index, { participants: target.value })} />
            <IconButton icon="trash" label="Retirer cette activité" onClick={() => set({ activities: without(activities, index) })} />
            <div className="ui-sf-line-state">
              {activity.settled ? (
                <Status kind="ok" label="Confirmée" />
              ) : (
                <ChoiceField label="État" options={ACTIVITY_STATUSES} value={activity.status} onChange={(status) => change(index, { status: status as ActivityStatus })} />
              )}
            </div>
          </div>
        )
      })}
      <Add label="Ajouter une activité" onClick={add} />
    </Section>
  )
}

export function MealsSection({ values, set, errors, options }: Part) {
  const { meals } = values
  const change = (index: number, patch: Partial<Meal>) => set({ meals: replace(meals, index, patch) })
  const add = () => set({ meals: [...meals, { id: '', kind: '', moment: '', date: values.arrivalDate, people: everyone(values), notes: '' }] })
  return (
    <Section icon="chef" title="Repas" summary={meals.length > 0 ? plural(meals.length, 'prestation') : ''} failed={has(errors, 'meals.')}>
      <p className="ui-hint">Qui s’en charge et où en est la demande se suivent dans Cuisine.</p>
      {meals.map((meal, index) => (
        <div key={index} className="ui-sf-line is-meal">
          <SearchableSelect label="Type" options={options.mealKinds} value={meal.kind} placeholder="Choisir…" error={errors[`meals.${index}.kind`]} onChange={(kind) => change(index, { kind })} />
          <SearchableSelect label="Moment" options={options.mealMoments} value={meal.moment} clearable placeholder="Midi, soir…" onChange={(moment) => change(index, { moment })} />
          <DateField label="Date" value={meal.date} hint={isOutside(meal.date, values) ? OUTSIDE : undefined} onChange={({ target }) => change(index, { date: target.value })} />
          <TextField label="Convives" {...people} value={meal.people} error={errors[`meals.${index}.people`]} onChange={({ target }) => change(index, { people: target.value })} />
          <IconButton icon="trash" label="Retirer ce repas" onClick={() => set({ meals: without(meals, index) })} />
          <TextField label="Précisions" placeholder="Intolérances, menu souhaité…" value={meal.notes} onChange={({ target }) => change(index, { notes: target.value })} />
        </div>
      ))}
      <Add label="Ajouter un repas" onClick={add} />
    </Section>
  )
}

export function TerraceSection({ values, set, errors, rate }: Pick<Part, 'values' | 'set' | 'errors'> & { rate: number | null }) {
  const { terraces } = values
  const change = (index: number, patch: Partial<Terrace>) => set({ terraces: replace(terraces, index, patch) })
  // Le premier jour du séjour qui n'est pas encore noté.
  const nextDay = () => daysOf(values).find((day) => !terraces.some(({ date }) => date === day)) ?? ''
  return (
    <Section icon="sun" title="Terrasse" summary={terraces.length > 0 ? plural(terraces.length, 'jour') : ''} failed={has(errors, 'terraces.')}>
      <p className="ui-hint">Pour un groupe qui n’occupe que la terrasse, un barbecue par exemple{rate === null ? '.' : ` : ${formatCents(rate)} par personne et par jour.`}</p>
      {terraces.map((terrace, index) => (
        <div key={index} className="ui-sf-line is-terrace">
          <DateField label="Date" value={terrace.date} error={errors[`terraces.${index}.date`]} hint={isOutside(terrace.date, values) ? OUTSIDE : undefined} onChange={({ target }) => change(index, { date: target.value })} />
          <TextField label="Personnes" {...people} value={terrace.people} error={errors[`terraces.${index}.people`]} onChange={({ target }) => change(index, { people: target.value })} />
          <IconButton icon="trash" label="Retirer ce jour" onClick={() => set({ terraces: without(terraces, index) })} />
        </div>
      ))}
      <Add label="Ajouter un jour" onClick={() => set({ terraces: [...terraces, { date: nextDay(), people: everyone(values) }] })} />
    </Section>
  )
}

const has = (errors: Part['errors'], prefix: string) => Object.keys(errors).some((key) => key.startsWith(prefix))

function Add({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <div>
      <Button small icon="plus" onClick={onClick}>
        {label}
      </Button>
    </div>
  )
}
