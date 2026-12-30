import { Link, useForm } from '@inertiajs/react'
import { useRef, type FormEvent } from 'react'

import {
  Button,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  IconButton,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type Household = {
  id: number
  name: string
  kind: string
  adults: number
  children: number
  movedInOn: string | null
  movedOutOn: string | null
  url: string
}

type Member = { id: number; name: string; kind: string; humanId: string; startedOn: string; endedOn: string }

export type HouseholdFormProps = {
  household: { name: string; kind: string; movedInOn: string; movedOutOn: string; notes: string; members: Member[] }
  today: string
  kinds: SelectOption[]
  memberKinds: SelectOption[]
  humans: SelectOption[]
  urls: { index: string; accounts: string; show: string | null }
}

// `id` : la personne en base ; vide pour une ligne ajoutée ici.
type MemberRow = Omit<Member, 'id'> & { key: number; id: number | null }

const LABELS = { name: 'Nom du ménage', kind: 'Type', movedInOn: 'Arrivée', movedOutOn: 'Départ', members: 'Composition', base: 'Le ménage' }

// Un ménage et ses membres, saisis ensemble. Chaque personne porte sa période de
// présence : c'est elle qui fait foi quand on recompte les adultes d'un mois
// passé. Une ligne sans nom est ignorée par Rails.
export function HouseholdForm({ household, today, kinds, memberKinds, humans, urls }: HouseholdFormProps) {
  const nextKey = useRef(household.members.length + 1)
  const blank = (key: number, startedOn: string): MemberRow => ({ key, id: null, name: '', kind: 'adult', humanId: '', startedOn, endedOn: '' })
  const { members, ...fields } = household
  const form = useForm({
    ...fields,
    members: [...members.map((member, index): MemberRow => ({ ...member, key: index })), blank(household.members.length, household.movedInOn || today)],
    // Les personnes retirées : Rails les supprime à l'enregistrement.
    removed: [] as number[],
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors(...(Object.keys(change) as (keyof typeof data)[]))
  }
  const setMember = (key: number, change: Partial<MemberRow>) =>
    set({ members: data.members.map((member) => (member.key === key ? { ...member, ...change } : member)) })
  const remove = (row: MemberRow) =>
    set({ members: data.members.filter((member) => member.key !== row.key), removed: row.id === null ? data.removed : [...data.removed, row.id] })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => {
      const kept = all.members.map((member) => ({
        ...(member.id === null ? {} : { id: member.id }),
        name: member.name,
        kind: member.kind,
        human_id: member.humanId,
        started_on: member.startedOn,
        ended_on: member.endedOn,
      }))
      // `reject_if` ignore une ligne sans nom, même à supprimer : on le garde.
      const gone = household.members.filter((member) => all.removed.includes(member.id)).map(({ id, name }) => ({ id, name, _destroy: '1' }))
      return {
        household: {
          name: all.name,
          kind: all.kind,
          moved_in_on: all.movedInOn,
          moved_out_on: all.movedOutOn,
          notes: all.notes,
          household_members_attributes: Object.fromEntries([...kept, ...gone].map((attributes, index) => [index, attributes])),
        },
      }
    })
    if (urls.show) form.patch(urls.show, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="Le ménage" hint="Un ménage habitant vit sur le domaine ; un ménage membre y participe sans y résider.">
          <TextField
            label={LABELS.name}
            required
            value={data.name}
            error={errors.name}
            placeholder="Famille Dupont, Chambre 3…"
            onChange={(event) => set({ name: event.target.value })}
          />
          <ChoiceField label={LABELS.kind} options={kinds} value={data.kind} error={errors.kind} onChange={(kind) => set({ kind })} />
          <div className="ui-form-row">
            <DateField label={LABELS.movedInOn} value={data.movedInOn} error={errors.movedInOn} onChange={(event) => set({ movedInOn: event.target.value })} />
            <DateField label={LABELS.movedOutOn} value={data.movedOutOn} error={errors.movedOutOn} onChange={(event) => set({ movedOutOn: event.target.value })} />
          </div>
          <TextArea label="Notes" rows={3} value={data.notes} onChange={(event) => set({ notes: event.target.value })} />
        </FormSection>
        <FormSection title="Composition" hint="Chaque personne porte sa période de présence : elle fait foi pour recompter les adultes d’un mois passé. Une ligne sans nom est ignorée. La fiche de l’équipe sert à payer la personne, au batch cooking par exemple.">
          {data.members.map((member, index) => (
            <div className="ui-ma-member" role="group" aria-label={member.name || `Personne ${index + 1}`} key={member.key}>
              <TextField label="Nom" value={member.name} autoComplete="off" onChange={(event) => setMember(member.key, { name: event.target.value })} />
              <SearchableSelect label="Statut" options={memberKinds} value={member.kind} onChange={(kind) => setMember(member.key, { kind })} />
              <SearchableSelect
                label="Fiche de l’équipe"
                options={humans}
                value={member.humanId}
                clearable
                placeholder="Aucune"
                onChange={(humanId) => setMember(member.key, { humanId })}
              />
              <DateField label="Depuis" value={member.startedOn} onChange={(event) => setMember(member.key, { startedOn: event.target.value })} />
              <DateField label="Jusqu’au" value={member.endedOn} onChange={(event) => setMember(member.key, { endedOn: event.target.value })} />
              <IconButton icon="trash" label={`Retirer ${member.name || 'cette ligne'}`} onClick={() => remove(member)} />
            </div>
          ))}
          {errors.members && <p className="ui-error">{errors.members}</p>}
          <div>
            <Button icon="plus" onClick={() => set({ members: [...data.members, blank(nextKey.current++, data.movedInOn || today)] })}>
              Ajouter une personne
            </Button>
          </div>
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {urls.show ? 'Enregistrer' : 'Créer le ménage'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.show ?? urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
