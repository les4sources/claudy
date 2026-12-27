// Ce qui s'ajoute au séjour ligne par ligne : activités, repas, terrasse.
import { useRef } from 'react'

import { formatCents } from '../../../utils/money'
import { plural } from '../../../utils/plural'
import { Button, DateField, IconButton, SearchableSelect, TextField } from '../../ui'
import { daysOf, isOutside } from './model'
import { Section } from './Section'
import type { Live, Meal, Part, Slot, Terrace, Values } from './types'

const replace = <T,>(rows: T[], index: number, patch: Partial<T>) => rows.map((row, other) => (other === index ? { ...row, ...patch } : row))
const without = <T,>(rows: T[], index: number) => rows.filter((_, other) => other !== index)
const everyone = (values: Values) => String((Number(values.adults) || 0) + (Number(values.children) || 0) || '')
const OUTSIDE = 'Hors des dates du séjour.'
const people = { type: 'number', min: 1, inputMode: 'numeric' } as const

export function ActivitiesSection({ values, set, live }: Pick<Part, 'values' | 'set'> & { live: Live }) {
  // Un créneau choisi garde son nom même quand les dates changent.
  const known = useRef<Record<string, Slot>>({})
  live.activities.forEach((slot) => (known.current[slot.id] = slot))
  const { activities } = values
  const free = live.activities.filter((slot) => !activities.some(({ availabilityId }) => availabilityId === String(slot.id)))
  return (
    <Section icon="compass" title="Activités" summary={activities.length > 0 ? plural(activities.length, 'activité') : ''}>
      {activities.map(({ availabilityId, participants }, index) => {
        const slot = known.current[availabilityId]
        return (
          <div key={availabilityId} className="ui-sf-line is-activity">
            <p>
              <b>{slot?.label ?? 'Activité retirée du catalogue'}</b>
              {slot && isOutside(slot.date, values) && <small>{OUTSIDE}</small>}
            </p>
            <TextField label="Participants" {...people} value={participants} onChange={({ target }) => set({ activities: replace(activities, index, { participants: target.value }) })} />
            <IconButton icon="trash" label="Retirer cette activité" onClick={() => set({ activities: without(activities, index) })} />
          </div>
        )
      })}
      {free.length > 0 ? (
        <SearchableSelect
          key={activities.length}
          label="Ajouter une activité"
          options={free.map((slot) => ({ value: String(slot.id), label: slot.label }))}
          value=""
          placeholder="Chercher un créneau…"
          onChange={(availabilityId) => availabilityId && set({ activities: [...activities, { availabilityId, participants: everyone(values) }] })}
        />
      ) : (
        <p className="ui-hint">{activities.length > 0 ? 'Pas d’autre créneau libre pendant le séjour.' : 'Aucun créneau libre pendant le séjour.'}</p>
      )}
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
