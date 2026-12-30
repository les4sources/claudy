// Le formulaire d'un événement, le même pour en créer un, en modifier un ou en
// dupliquer un (`Settings::EventProps`).
import { centsToInput } from '../../utils/money'
import { ChoiceField, DateField, FormSection, MoneyField, Notice, PeoplePicker, SearchableSelect, TextField, type AvatarPerson, type ChoiceOption, type EditorUrls, type SelectOption } from '../ui'
import { DescriptionField, priceError, priceParam } from './fields'
import { RecordForm, type RecordShell } from './RecordForm'

type Organizer = { id: number; weight: number }

export type EventFormProps = RecordShell & {
  event: {
    name: string
    eventCategoryId: string
    url: string
    startsAtDate: string
    startsAtTime: string
    endsAtDate: string
    endsAtTime: string
    attendees: string
    salesAmountCents: number | null
    teamId: string
    organizerSharePercent: string
    location: string
    webPageUrl: string
    notesHtml: string
  }
  organizers: Organizer[]
  people: (AvatarPerson & { id: number })[]
  categories: ChoiceOption[]
  teams: SelectOption[]
  generalSharePercent: number
  source: { id: number; name: string } | null
  editor: EditorUrls
}

const LABELS = {
  name: 'Nom',
  eventCategoryId: 'Type',
  eventCategory: 'Type',
  url: 'Adresse pour s’inscrire',
  startsAtDate: 'Du',
  startsAtTime: 'À partir de',
  endsAtDate: 'Au',
  endsAtTime: 'Jusqu’à',
  attendees: 'Nombre de participants',
  salesAmount: 'Montant des ventes',
  teamId: 'Pôle',
  organizerSharePercent: 'Part des organisateurs (%)',
  location: 'Lieu',
  webPageUrl: 'Page web de l’événement',
}

export function EventForm({ event, organizers, people, categories, teams, generalSharePercent, source, editor, ...shell }: EventFormProps) {
  const { salesAmountCents, notesHtml, ...fields } = event
  return (
    <RecordForm
      {...shell}
      section="Événements"
      title={shell.persisted ? event.name : source ? `Copie de « ${source.name} »` : 'Nouvel événement'}
      initial={{ ...fields, salesAmount: centsToInput(salesAmountCents), notes: notesHtml, organizers }}
      labels={LABELS}
      check={(data) => ({
        name: data.name.trim() ? undefined : 'Donne-lui un nom.',
        eventCategoryId: data.eventCategoryId ? undefined : 'Choisis un type.',
        startsAtDate: data.startsAtDate ? undefined : 'Donne le jour du début.',
        endsAtDate: !data.endsAtDate
          ? 'Donne le jour de la fin.'
          : `${data.endsAtDate} ${data.endsAtTime}` < `${data.startsAtDate} ${data.startsAtTime}`
            ? 'La fin vient après le début.'
            : undefined,
        salesAmount: priceError(data.salesAmount),
      })}
      payload={(data) => ({
        event: {
          name: data.name,
          event_category_id: data.eventCategoryId,
          url: data.url,
          web_page_url: data.webPageUrl,
          starts_at_date: data.startsAtDate,
          starts_at_time: data.startsAtTime,
          ends_at_date: data.endsAtDate,
          ends_at_time: data.endsAtTime,
          attendees: data.attendees,
          sales_amount: priceParam(data.salesAmount),
          notes: data.notes,
          team_id: data.teamId,
          organizer_share_percent: data.organizerSharePercent,
          // Tout le monde, coché ou non : une absence ne retirerait personne.
          organizers: Object.fromEntries(
            people.map(({ id }) => {
              const chosen = data.organizers.find((organizer) => organizer.id === id)
              return [id, { selected: chosen ? '1' : '0', weight: String(chosen?.weight ?? 1) }]
            }),
          ),
          location: data.location,
          ...(source && { duplicate_of_id: source.id }),
        },
      })}
      submitLabel="Ajouter l’événement"
      remove={{ title: `Supprimer « ${event.name} » ?`, confirmLabel: 'Supprimer l’événement' }}
    >
      {({ data, errors, set, bind }) => {
        // La fin suit le début tant qu'elle n'a pas sa propre date.
        const chooseStart = (date: string) => set({ startsAtDate: date, ...(!data.endsAtDate || data.endsAtDate === data.startsAtDate || data.endsAtDate < date ? { endsAtDate: date } : {}) })
        const chooseOrganizers = (ids: number[]) => set({ organizers: ids.map((id) => data.organizers.find((organizer) => organizer.id === id) ?? { id, weight: 1 }) })
        return (
          <>
            {source && <Notice>Tout vient de « {source.name} », sauf les dates, les participants, les ventes et la page web. Choisis les nouvelles dates, puis ajoute la page de cette édition.</Notice>}
            <FormSection title="L’événement">
              <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
              <ChoiceField label={LABELS.eventCategoryId} options={categories} value={data.eventCategoryId} error={errors.eventCategoryId ?? errors.eventCategory} onChange={(eventCategoryId) => set({ eventCategoryId })} />
              <div className="ui-form-row">
                <DateField label={LABELS.startsAtDate} value={data.startsAtDate} error={errors.startsAtDate} onChange={({ target }) => chooseStart(target.value)} />
                <TextField type="time" label={LABELS.startsAtTime} {...bind('startsAtTime')} />
                <DateField label={LABELS.endsAtDate} {...bind('endsAtDate')} />
                <TextField type="time" label={LABELS.endsAtTime} {...bind('endsAtTime')} />
              </div>
              <p className="ui-hint">Toute la journée ? Laisse les heures vides.</p>
              <TextField type="url" label={LABELS.url} hint="La page où l’on s’inscrit, sur Punchpass par exemple." autoComplete="off" {...bind('url')} />
              <TextField
                label={LABELS.webPageUrl}
                placeholder="https://www.les4sources.be/evenements/…"
                hint="Colle l’adresse de sa page sur notre site : ses visites s’affichent sur la fiche."
                autoComplete="off"
                {...bind('webPageUrl')}
              />
              <TextField label={LABELS.location} placeholder="La grange" {...bind('location')} />
              <DescriptionField label="Notes internes" html={notesHtml} editor={editor} onChange={(notes) => set({ notes })} />
            </FormSection>
            <FormSection title="Le bilan" hint="Le montant des ventes est une estimation : il s’efface dès qu’une recette est rattachée.">
              <div className="ui-form-row">
                <TextField type="number" min={0} label={LABELS.attendees} {...bind('attendees')} />
                <MoneyField label={LABELS.salesAmount} {...bind('salesAmount')} />
              </div>
            </FormSection>
            <FormSection title="Le partage" hint="Ce qui reste après les frais fixes se partage entre les organisateurs et Les 4 Sources.">
              <div className="ui-form-row">
                <SearchableSelect label={LABELS.teamId} options={teams} value={data.teamId} clearable placeholder="Aucun pôle" onChange={(teamId) => set({ teamId })} />
                <TextField type="number" min={0} max={100} label={LABELS.organizerSharePercent} hint={`Vide : le taux général, ${generalSharePercent} %.`} {...bind('organizerSharePercent')} />
              </div>
              <PeoplePicker label="Organisateurs" multiple people={people} selected={data.organizers.map(({ id }) => id)} onChange={chooseOrganizers} />
              {data.organizers.length > 1 && (
                <div className="ui-field">
                  <span className="ui-label">Poids de chacun</span>
                  <div className="ui-ev-weights">
                    {data.organizers.map(({ id, weight }) => (
                      <TextField
                        key={id}
                        type="number"
                        min={1}
                        label={people.find((person) => person.id === id)?.name ?? ''}
                        value={weight || ''}
                        onChange={({ target }) => set({ organizers: data.organizers.map((organizer) => (organizer.id === id ? { id, weight: Number(target.value) } : organizer)) })}
                      />
                    ))}
                  </div>
                  <p className="ui-hint">Des poids égaux donnent des parts égales.</p>
                </div>
              )}
            </FormSection>
          </>
        )
      }}
    </RecordForm>
  )
}
