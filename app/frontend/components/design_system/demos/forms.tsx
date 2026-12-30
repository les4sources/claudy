import { useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import {
  Button,
  CheckboxField,
  ChoiceField,
  DateField,
  DateRangeField,
  FileField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  MultiChoiceField,
  PeoplePicker,
  RichTextEditor,
  RichTextView,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
} from '../../ui'
import { isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../../utils/money'
import { ACCOUNTS, PEOPLE } from '../fixtures'
import { Rules, Specimen } from '../Specimen'
import type { DsProps } from '../types'

const SERVICES = [
  { value: 'midi', label: 'Midi' },
  { value: 'gouter', label: 'Goûter' },
  { value: 'soir', label: 'Soir' },
]

const NOTES = [
  { value: 'yellow', label: 'Nettoyages', postit: 'yellow' },
  { value: 'pink', label: 'Activités', postit: 'pink' },
]
const TYPES = [
  { value: 'conseil', label: 'Conseil', color: '#047857' },
  { value: 'chantier', label: 'Chantier', color: '#b45309' },
  { value: 'souper', label: 'Souper', color: '#a21caf' },
]

const TEAMS = [
  { value: 'accueil', label: 'Accueil' },
  { value: 'cuisine', label: 'Cuisine' },
  { value: 'terrain', label: 'Terrain' },
]

export function FieldsDemo() {
  const [text, setText] = useState('Buffet du samedi')
  const [money, setMoney] = useState('125,50')
  const [checked, setChecked] = useState(true)
  const [files, setFiles] = useState<File[]>([])
  const [service, setService] = useState('midi')
  const [stay, setStay] = useState({ from: '2027-01-08', to: '2027-01-10' })
  const [type, setType] = useState('chantier')
  const [note, setNote] = useState('yellow')
  const [teams, setTeams] = useState(['accueil', 'terrain'])
  return (
    <>
      <Specimen title="Texte, montant, date" note="Toujours un libellé au-dessus. L’aide et l’erreur se placent au même endroit, sous le champ." code={'<TextField label="Libellé" hint="…" error={errors.label} />'}>
        <div className="ui-form-row">
          <TextField label="Libellé" value={text} onChange={(event) => setText(event.target.value)} hint="Ce que verra la compta." />
          <MoneyField label="Montant" value={money} onChange={(event) => setMoney(event.target.value)} hint="« 12,50 », « 12.5 » ou « 1 200 »." />
          <DateField label="Date" defaultValue="2027-01-08" />
        </div>
      </Specimen>
      <Specimen
        title="Une période"
        note="L’arrivée puis le départ, sur deux mois côte à côte ; la durée suit sous la souris. Deux fois le même jour : à la journée. Au clavier : flèches, Début, Fin, Page haut et Page bas."
        code={'<DateRangeField from={from} to={to} onFrom={setFrom} onTo={setTo} onClear={clear} />'}
      >
        <DateRangeField {...stay} onFrom={(from) => setStay({ from, to: stay.to < from ? '' : stay.to })} onTo={(to) => setStay({ ...stay, to })} onClear={() => setStay({ from: '', to: '' })} />
      </Specimen>
      <Specimen title="États" note="Erreur renvoyée par Rails, champ désactivé, champ obligatoire.">
        <div className="ui-form-row">
          <TextField label="Libellé" defaultValue="" error="Donne un libellé." />
          <TextField label="Numéro de facture" defaultValue="F-2027-014" disabled hint="Donné à l’émission, ne change plus." />
          <TextField label="Email du client" type="email" required placeholder="prenom@exemple.be" />
        </div>
      </Specimen>
      <Specimen title="Un choix parmi quelques-uns" note="Moins de sept choix, courts : tous visibles, un clic suffit. Au-delà, la liste cherchable." code={'<ChoiceField label="Service" options={options} value={value} onChange={setValue} />'}>
        <div className="ui-form-row">
          <ChoiceField label="Service" options={SERVICES} value={service} onChange={setService} />
          <ChoiceField label="Service" options={SERVICES} value="" onChange={() => {}} error="Choisis un service." />
        </div>
      </Specimen>
      <Specimen title="Avec une couleur, ou plusieurs choix" note="La couleur du type devant son nom. Plusieurs choix : les mêmes pastilles, de vraies cases dessous." code={'<MultiChoiceField label="Pôles concernés" options={teams} values={values} onChange={setValues} />'}>
        <div className="ui-form-row">
          <ChoiceField label="Type de rassemblement" options={TYPES} value={type} onChange={setType} />
          <ChoiceField label="Type de note" options={NOTES} value={note} onChange={setNote} />
          <MultiChoiceField label="Pôles concernés" options={TEAMS} values={teams} onChange={setTeams} hint="Aucun pôle : le rassemblement est transversal." />
        </div>
      </Specimen>
      <Specimen title="Texte long, case, fichier">
        <div className="ui-form">
          <TextArea label="Note interne" rows={3} defaultValue="Arrivée tardive, clé dans la boîte." hint="Visible par l’équipe seulement." />
          <CheckboxField label="Déjà payée" checked={checked} onChange={(event) => setChecked(event.target.checked)} hint="La facture ne passera pas dans « À payer »." />
          <FileField label="Pièce justificative" accept="application/pdf,image/*" onFiles={setFiles} hint={files.length ? `${files[0].name} choisi.` : 'PDF ou photo.'} />
        </div>
      </Specimen>
      <Rules
        dos={['Des libellés qui disent ce qu’on attend (« Montant TVA comprise »).', 'Une erreur dit quoi faire (« Donne un libellé. »), pas ce qui manque.']}
        donts={['Le texte d’exemple (placeholder) à la place du libellé.', 'Une liste déroulante du navigateur : toute liste passe par la liste cherchable.']}
      />
    </>
  )
}

export function SelectDemo() {
  const [account, setAccount] = useState('601100')
  const [optional, setOptional] = useState('')
  return (
    <>
      <Specimen
        title="Liste cherchable"
        note="Tape quelques lettres, sans casse ni accents (« energie » trouve « Énergie »). Flèches, Entrée, Échap. Traverser le champ au clavier ne change rien : il faut taper ou parcourir pour choisir. La liste ne se coupe jamais, même dans une fenêtre."
        code={'<SearchableSelect label="Compte" options={accounts} value={value} onChange={setValue} name="account_id" />'}
      >
        <div className="ui-form-row">
          <SearchableSelect label="Compte" options={ACCOUNTS} value={account} onChange={setAccount} name="account_id" />
          <SearchableSelect label="Pôle (facultatif)" options={[{ value: 'accueil', label: 'Accueil' }, { value: 'cuisine', label: 'Cuisine' }, { value: 'jardin', label: 'Jardin' }]} value={optional} onChange={setOptional} clearable hint="On peut le laisser vide." />
          <SearchableSelect label="Compte" options={ACCOUNTS} value="" onChange={() => undefined} error="Choisis un compte." />
        </div>
      </Specimen>
      <Rules dos={['Toujours elle, même pour 3 choix.', '« clearable » quand le choix est facultatif.']} donts={['Une liste déroulante du navigateur (un test l’interdit dans app/frontend).']} />
    </>
  )
}

// Le vrai aller-retour : erreurs de Rails sous les champs ET en tête,
// message au succès.
export function FormDemo({ props }: { props: DsProps }) {
  const form = useForm({ label: '', amount: '', account: '', date: '', note: '', paid: false })

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (isUnreadable(form.data.amount)) return form.setError('essai.amountCents' as never, UNREADABLE_AMOUNT as never)
    form.transform((data) => ({
      essai: { label: data.label, amount_cents: toCents(data.amount), account: data.account, date: data.date, note: data.note, paid: data.paid },
    }))
    form.post(props.urls.essai, { preserveScroll: true, onSuccess: () => form.reset() })
  }

  const errors = form.errors as Record<string, string | undefined>
  const error = (key: string) => errors[`essai.${key}`]
  const clear = (key: string) => form.clearErrors(`essai.${key}` as never)

  return (
    <>
      <Specimen
        title="Formulaire complet, envoyé pour de vrai"
        note="Envoie-le vide : Rails refuse, l’écran revient au résumé, chaque erreur y mène à son champ et reste aussi dessous. Rempli, il répond par un message. Quitte-le à moitié rempli : il demande d’abord. Rien n’est enregistré."
        code={'<FormErrors errors={form.errors} labels={{ label: "Libellé" }} /> · <FormSection title="…">…</FormSection> · <UnsavedGuard dirty={form.isDirty} />'}
      >
        <UnsavedGuard dirty={form.isDirty} />
        <form className="ui-form" onSubmit={submit} noValidate>
          <FormErrors errors={errors} labels={{ label: 'Libellé', amountCents: 'Montant', account: 'Compte', date: 'Date' }} />
          <FormSection title="La dépense" hint="Ce qui a été acheté, et combien.">
            <TextField
              label="Libellé"
              value={form.data.label}
              error={error('label')}
              onChange={(event) => {
                form.setData('label', event.target.value)
                clear('label')
              }}
            />
            <div className="ui-form-row">
              <MoneyField
                label="Montant"
                value={form.data.amount}
                error={error('amountCents')}
                onChange={(event) => {
                  form.setData('amount', event.target.value)
                  clear('amountCents')
                }}
              />
              <DateField
                label="Date"
                value={form.data.date}
                error={error('date')}
                onChange={(event) => {
                  form.setData('date', event.target.value)
                  clear('date')
                }}
              />
            </div>
          </FormSection>
          <FormSection title="La comptabilité" hint="Le compte se choisit dans la liste ; la note aide la compta.">
            <SearchableSelect
              label="Compte"
              options={ACCOUNTS}
              value={form.data.account}
              error={error('account')}
              onChange={(value) => {
                form.setData('account', value)
                clear('account')
              }}
            />
            <TextArea label="Note" rows={2} value={form.data.note} onChange={(event) => form.setData('note', event.target.value)} />
            <CheckboxField label="Déjà payée" checked={form.data.paid} onChange={(event) => form.setData('paid', event.target.checked)} />
          </FormSection>
          <FormActions>
            <Button type="submit" variant="primary" loading={form.processing}>
              Enregistrer
            </Button>
            <Button variant="ghost" onClick={() => form.reset()}>
              Annuler
            </Button>
          </FormActions>
        </form>
      </Specimen>
      <Rules dos={['L’action principale à gauche, en premier.', 'Les sections pour les formulaires de plus de 6 champs.', 'Ce qui est tapé reste après un refus.']} donts={['Vider le formulaire après une erreur.']} />
    </>
  )
}

const PEOPLE_WITH_NAMESAKE = [...PEOPLE, { id: 11, name: 'Camille Noël', initials: 'CN', tone: 'g', photoUrl: null }]

export function PeopleDemo() {
  const [one, setOne] = useState<number[]>([2])
  const [many, setMany] = useState<number[]>([1, 3])
  return (
    <>
      <Specimen title="Une personne" note="Des pastilles avec avatar et prénom (le nom entier au survol) ; la recherche apparaît dès qu’il y a plus de 8 personnes." code={'<PeoplePicker label="Porteur" people={people} selected={ids} onChange={setIds} />'}>
        <PeoplePicker label="Porteur" people={PEOPLE.slice(0, 5)} selected={one} onChange={setOne} />
      </Specimen>
      <Specimen title="Plusieurs, avec recherche" note="La recherche trouve aussi par le nom. Deux prénoms identiques : l’initiale du nom les distingue.">
        <PeoplePicker label="Participants" people={PEOPLE_WITH_NAMESAKE} selected={many} onChange={setMany} multiple />
      </Specimen>
    </>
  )
}

export function RichTextDemo({ props }: { props: DsProps }) {
  const [html, setHtml] = useState('<p>Penser au <strong>bois</strong> pour le poêle.</p><ul><li>deux paniers</li><li>allume-feux</li></ul>')
  return (
    <>
      <Specimen title="Éditeur" note="L’éditeur Lexxy (gras, listes, liens, images)." code={'<RichTextEditor label="Note" initialHtml={…} onChange={setHtml} directUploadUrl={…} blobUrlTemplate={…} />'}>
        <RichTextEditor label="Note interne" initialHtml={html} onChange={setHtml} directUploadUrl={props.urls.directUpload} blobUrlTemplate={props.urls.blobTemplate} rows="6rem" />
      </Specimen>
      <Specimen title="Texte seul" note="Sans adresse d’envoi : la mise en forme, sans image ni fichier." code={'<RichTextEditor label="Notes" initialHtml={…} onChange={setNotes} />'}>
        <RichTextEditor label="Notes" initialHtml="<p>Un quart de tour <strong>vers la droite</strong>.</p>" onChange={() => {}} rows="6rem" />
      </Specimen>
      <Specimen title="Note courte" note="Gras, italique, barré, souligné et puces, rien d’autre : les notes d’un séjour." code={'<RichTextEditor label="Note" simple initialHtml={…} onChange={setNote} />'}>
        <RichTextEditor label="Note courte" initialHtml="<p>Arrive <strong>tard</strong>.</p>" onChange={() => {}} rows="4rem" simple />
      </Specimen>
      <Specimen title="Lecture" note="Le HTML déjà assaini par Rails, jamais un texte venu d’ailleurs." code={'<RichTextView html={note} />'}>
        <RichTextView html={html} />
      </Specimen>
    </>
  )
}
