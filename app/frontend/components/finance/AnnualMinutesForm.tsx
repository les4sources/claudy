import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { Button, DateField, FormActions, FormErrors, FormSection, IconButton, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../ui'

type Person = { name: string; attendance: string; representedBy: string; shares: string }

export type AnnualMinutesFormProps = {
  yearId: string
  yearLabel: string
  rules: { ofMeeting: string; memberLabel: string; members: string; noticeDays: number | null; shares: boolean; remembersPeople: boolean }
  deadline: { date: string; label: string }
  attendances: SelectOption[]
  meeting: {
    heldOn: string
    convenedOn: string
    startedAt: string
    place: string
    chair: string
    secretary: string
    seat: string
    companyNumber: string
    people: Person[]
  }
  urls: { create: string; accounts: string }
}

const LABELS = {
  heldOn: 'Date de la réunion',
  startedAt: 'Heure de début',
  convenedOn: 'Convocation envoyée le',
  place: 'Lieu',
  chair: 'Présidence',
  secretary: 'Secrétariat',
  seat: 'Siège',
  companyNumber: 'Numéro d’entreprise',
  people: 'Personnes',
}

const NOBODY: Person = { name: '', attendance: '', representedBy: '', shares: '' }

// Jours entre deux dates ISO, `null` tant qu'il en manque une.
export function daysBetween(from: string, to: string): number | null {
  const days = (Date.parse(to) - Date.parse(from)) / 86_400_000
  return Number.isNaN(days) ? null : Math.round(days)
}

// La réunion qui approuve les comptes : quand, où, qui. Seuls la date et un nom
// sont exigés, tout le reste peut rester « à compléter » dans le PV.
export function AnnualMinutesForm({ yearId, rules, deadline, attendances, meeting, urls }: AnnualMinutesFormProps) {
  const form = useForm({ ...meeting, people: meeting.people.length > 0 ? meeting.people : [NOBODY] })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors(...(Object.keys(change) as never[]))
  }
  const setPerson = (at: number, change: Partial<Person>) => set({ people: data.people.map((person, index) => (index === at ? { ...person, ...change } : person)) })

  const notice = daysBetween(data.convenedOn, data.heldOn)
  const tooShort = rules.noticeDays !== null && notice !== null && notice >= 0 && notice < rules.noticeDays
  const late = data.heldOn > deadline.date

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      fiscal_year_id: yearId,
      meeting: {
        held_on: all.heldOn,
        convened_on: all.convenedOn,
        started_at: all.startedAt,
        place: all.place,
        chair: all.chair,
        secretary: all.secretary,
        seat: all.seat,
        company_number: all.companyNumber,
        people: all.people.map((person) => ({ name: person.name, attendance: person.attendance, represented_by: person.representedBy, shares: person.shares })),
      },
    }))
    form.post(urls.create, { preserveScroll: true })
  }

  const text = (name: 'startedAt' | 'place' | 'chair' | 'secretary' | 'seat' | 'companyNumber', props: { placeholder?: string; hint?: string } = {}) => (
    <TextField label={LABELS[name]} value={data[name]} error={errors[name]} autoComplete="off" {...props} onChange={(event) => set({ [name]: event.target.value })} />
  )

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="La réunion" hint={`Le PV sera celui ${rules.ofMeeting}. Un champ laissé vide y reste « à compléter ».`}>
          <div className="ui-form-row">
            <DateField
              label={LABELS.heldOn}
              required
              value={data.heldOn}
              error={errors.heldOn}
              hint={late ? `Le délai légal de six mois s’arrête le ${deadline.label}.` : `Au plus tard le ${deadline.label}.`}
              onChange={(event) => set({ heldOn: event.target.value })}
            />
            {text('startedAt', { placeholder: '20h' })}
            <DateField
              label={LABELS.convenedOn}
              value={data.convenedOn}
              error={errors.convenedOn}
              hint={
                tooShort
                  ? `${notice} jour${notice > 1 ? 's' : ''} seulement : il en faut ${rules.noticeDays}, sauf si tout le monde est présent ou représenté.`
                  : rules.noticeDays !== null
                    ? `Au moins ${rules.noticeDays} jours avant, par écrit.`
                    : undefined
              }
              onChange={(event) => set({ convenedOn: event.target.value })}
            />
          </div>
          {text('place')}
          <div className="ui-form-row">
            {text('chair', { placeholder: 'Prénom et nom' })}
            {text('secretary', { placeholder: 'Prénom et nom' })}
          </div>
        </FormSection>
        <FormSection
          title={`Les ${rules.members}`}
          hint={
            rules.remembersPeople
              ? 'Claudy garde cette liste pour l’an prochain. Une personne excusée ne signe pas.'
              : 'Claudy ne garde pas ces noms, mais le PV les contient : toute personne qui a accès à Documents pourra les lire.'
          }
        >
          {errors.people && <p className="ui-error">{errors.people}</p>}
          {data.people.map((person, index) => {
            const who = person.name.trim() || `${rules.memberLabel} ${index + 1}`
            const others = data.people.filter((other, at) => at !== index && other.name.trim()).map((other) => ({ value: other.name.trim(), label: other.name.trim() }))
            return (
              <div key={index} style={{ display: 'flex', alignItems: 'flex-end', gap: 8 }}>
                <div className="ui-form-row" style={{ flex: 1 }}>
                  <TextField label={`${rules.memberLabel} ${index + 1}`} value={person.name} placeholder="Prénom et nom" autoComplete="off" onChange={(event) => setPerson(index, { name: event.target.value })} />
                  <SearchableSelect label="Présence" options={attendances} value={person.attendance} onChange={(attendance) => setPerson(index, { attendance })} />
                  {person.attendance === 'represented' && (
                    <SearchableSelect label="Représenté·e par" options={others} value={person.representedBy} placeholder="Choisir" onChange={(representedBy) => setPerson(index, { representedBy })} />
                  )}
                  {rules.shares && <TextField label="Actions" inputMode="numeric" value={person.shares} onChange={(event) => setPerson(index, { shares: event.target.value })} />}
                </div>
                {data.people.length > 1 && <IconButton icon="trash" label={`Retirer : ${who}`} onClick={() => set({ people: data.people.filter((_, at) => at !== index) })} />}
              </div>
            )
          })}
          <div>
            <Button small icon="plus" onClick={() => set({ people: [...data.people, NOBODY] })}>
              Ajouter une personne
            </Button>
          </div>
        </FormSection>
        <FormSection title="La structure" hint="Ces mentions figurent en tête du PV. Claudy les garde pour l’an prochain.">
          <div className="ui-form-row">
            {text('seat')}
            {text('companyNumber')}
          </div>
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Préparer le PV
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.accounts}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
