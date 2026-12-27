// Le réglage d'un pôle (`Settings::TeamProps`) ; ses membres, sous sa fiche, se
// changent chacun d'un geste.
import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { sendVisit } from '../../utils/visits'
import { ActionButton, Avatar, Button, Card, ChoiceField, Empty, FormSection, SearchableSelect, Table, TextField, type AvatarPerson, type EditorUrls, type SelectOption } from '../ui'
import { DescriptionField } from './fields'
import { RecordForm, type RecordShell } from './RecordForm'

type Members = {
  list: { id: number; person: AvatarPerson; role: string; url: string }[]
  roles: SelectOption[]
  addable: SelectOption[]
  url: string
}

export type TeamFormProps = RecordShell & {
  team: { name: string; kind: string; analyticCode: string; parentId: string; descriptionHtml: string }
  kinds: SelectOption[]
  parents: SelectOption[]
  // Rien tant que le pôle n'est pas créé.
  members: Members | null
  editor: EditorUrls
}

const LABELS = { name: 'Nom', kind: 'Type', analyticCode: 'Code analytique', parentId: 'Rattaché à', parent: 'Rattaché à' }

export function TeamForm({ team, kinds, parents, members, editor, ...shell }: TeamFormProps) {
  const { descriptionHtml, ...fields } = team
  return (
    <>
      <RecordForm
        {...shell}
        section="Pôles"
        title={shell.persisted ? team.name : 'Nouveau pôle'}
        initial={{ ...fields, description: descriptionHtml }}
        labels={LABELS}
        check={(data) => ({ name: data.name.trim() ? undefined : 'Donne-lui un nom.' })}
        payload={(data) => ({
          team: { name: data.name, kind: data.kind, analytic_code: data.analyticCode, parent_id: data.parentId, description: data.description },
        })}
        submitLabel="Créer le pôle"
        remove={{ title: `Supprimer le pôle ${team.name} ?`, text: 'Ses écritures et ses projets restent, mais le pôle quitte les listes.', confirmLabel: 'Supprimer le pôle' }}
      >
        {({ data, errors, set, bind }) => (
          <FormSection title="Le pôle">
            <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
            <ChoiceField label={LABELS.kind} options={[{ value: '', label: 'Non classé' }, ...kinds]} value={data.kind} error={errors.kind} onChange={(kind) => set({ kind })} />
            <div className="ui-form-row">
              <SearchableSelect
                label={LABELS.parentId}
                options={parents}
                value={data.parentId}
                clearable
                placeholder="Aucun autre pôle"
                hint="Un pôle rattaché ne peut pas en regrouper d’autres : deux niveaux, pas trois."
                error={errors.parent ?? errors.parentId}
                onChange={(parentId) => set({ parentId })}
              />
              <TextField label={LABELS.analyticCode} hint="Facultatif, pour le rapprocher du plan analytique." autoComplete="off" {...bind('analyticCode')} />
            </div>
            <DescriptionField label="Description" html={descriptionHtml} editor={editor} onChange={(description) => set({ description })} />
          </FormSection>
        )}
      </RecordForm>
      {members && <MembersCard members={members} />}
    </>
  )
}

function MembersCard({ members: { list, roles, addable, url } }: { members: Members }) {
  return (
    <div className="ui-form ui-team-members">
      <Card title="Membres" sub="Chaque changement est enregistré tout de suite." badge={list.length || undefined}>
        <Table
          caption="Membres du pôle"
          rows={list}
          rowKey={(member) => member.id}
          empty={<Empty>Personne dans ce pôle pour l’instant.</Empty>}
          columns={[
            {
              key: 'name',
              label: 'Nom',
              render: ({ person }) => (
                <span className="ui-set-name">
                  <Avatar person={person} />
                  {person.name}
                </span>
              ),
            },
            {
              key: 'role',
              label: 'Rôle',
              mobile: 'bare',
              render: ({ person, role, url: memberUrl }) => (
                <SearchableSelect
                  label={`Rôle de ${person.name}`}
                  hideLabel
                  options={roles}
                  value={role}
                  onChange={(next) => next !== role && sendVisit('patch', memberUrl, { team_membership: { role: next } }).catch(() => {})}
                />
              ),
            },
            {
              key: 'remove',
              label: 'Retirer',
              actions: true,
              align: 'right',
              render: ({ person, url: memberUrl }) => (
                <ActionButton small variant="ghost" href={memberUrl} method="delete" confirm={{ title: `Retirer ${person.name} de ce pôle ?`, confirmLabel: 'Retirer du pôle', danger: true }}>
                  Retirer
                </ActionButton>
              ),
            },
          ]}
        />
        {addable.length === 0 ? <p className="ui-hint">Tout le monde est déjà dans ce pôle.</p> : <AddMember roles={roles} people={addable} url={url} />}
      </Card>
    </div>
  )
}

function AddMember({ roles, people, url }: { roles: SelectOption[]; people: SelectOption[]; url: string }) {
  const form = useForm({ humanId: '', role: 'member' })
  const errors = form.errors as Record<string, string | undefined>
  const add = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.humanId) return form.setError('humanId', 'Choisis une personne.')
    form.transform(({ humanId, role }) => ({ team_membership: { human_id: humanId, role } }))
    form.post(url, { preserveScroll: true, onSuccess: () => form.reset() })
  }
  return (
    <form className="ui-team-add" onSubmit={add} noValidate>
      <SearchableSelect
        label="Ajouter une personne"
        options={people}
        value={form.data.humanId}
        error={errors.humanId ?? errors.human}
        onChange={(humanId) => {
          form.setData('humanId', humanId)
          form.clearErrors()
        }}
      />
      <ChoiceField label="Rôle" options={roles} value={form.data.role} onChange={(role) => form.setData('role', role)} />
      <Button type="submit" loading={form.processing}>
        Ajouter au pôle
      </Button>
    </form>
  )
}
