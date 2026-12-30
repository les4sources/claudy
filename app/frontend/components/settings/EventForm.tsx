// Le formulaire d'un événement, le même pour en créer un, en modifier un ou en
// dupliquer un (`Settings::EventProps`).
import { centsToInput } from '../../utils/money'
import { ChoiceField, DateField, FormSection, MoneyField, Notice, PeoplePicker, SearchableSelect, TextArea, TextField, type AvatarPerson, type ChoiceOption, type EditorUrls, type SelectOption } from '../ui'
import { DescriptionField, PhotoField, priceError, priceParam } from './fields'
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
    summary: string
    location: string
    priceText: string
    videoUrl: string
    notesHtml: string
    publicDescriptionHtml: string
    imageUrl: string | null
    slug: string
  }
  organizers: Organizer[]
  people: (AvatarPerson & { id: number })[]
  categories: ChoiceOption[]
  teams: SelectOption[]
  generalSharePercent: number
  summaryMax: number
  publishedPath: string | null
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
  summary: 'Résumé',
  location: 'Lieu',
  priceText: 'Prix',
  videoUrl: 'Vidéo YouTube',
  image: 'Image de couverture',
  slug: 'Adresse sur le site',
}

export function EventForm({ event, organizers, people, categories, teams, generalSharePercent, summaryMax, publishedPath, source, editor, ...shell }: EventFormProps) {
  const { salesAmountCents, notesHtml, publicDescriptionHtml, imageUrl, ...fields } = event
  return (
    <RecordForm
      {...shell}
      section="Événements"
      title={shell.persisted ? event.name : source ? `Copie de « ${source.name} »` : 'Nouvel événement'}
      initial={{ ...fields, salesAmount: centsToInput(salesAmountCents), notes: notesHtml, publicDescription: publicDescriptionHtml, image: null as File | null, organizers }}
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
          summary: data.summary,
          location: data.location,
          price_text: data.priceText,
          video_url: data.videoUrl,
          public_description: data.publicDescription,
          ...(data.image && { image: data.image }),
          ...(!publishedPath && { slug: data.slug }),
          ...(source && { duplicate_of_id: source.id }),
        },
      })}
      submitLabel="Ajouter l’événement"
      remove={{ title: `Supprimer « ${event.name} » ?`, text: publishedPath ? 'Il disparaît aussi du site.' : undefined, confirmLabel: 'Supprimer l’événement' }}
    >
      {({ data, errors, set, bind }) => {
        // La fin suit le début tant qu'elle n'a pas sa propre date.
        const chooseStart = (date: string) => set({ startsAtDate: date, ...(!data.endsAtDate || data.endsAtDate === data.startsAtDate || data.endsAtDate < date ? { endsAtDate: date } : {}) })
        const chooseOrganizers = (ids: number[]) => set({ organizers: ids.map((id) => data.organizers.find((organizer) => organizer.id === id) ?? { id, weight: 1 }) })
        return (
          <>
            {source && <Notice>Tout vient de « {source.name} », sauf les dates, les participants et les ventes. Choisis les nouvelles dates : la copie reste un brouillon jusqu’à sa publication.</Notice>}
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
            <FormSection title="Sur le site" hint="Ce que le public lit sur les4sources.be, une fois l’événement publié depuis sa fiche.">
              <TextArea label={LABELS.summary} rows={2} maxLength={summaryMax} hint={`Une ou deux phrases, ${summaryMax} caractères au plus.`} {...bind('summary')} />
              <div className="ui-form-row">
                <TextField label={LABELS.location} placeholder="La grange" {...bind('location')} />
                <TextField label={LABELS.priceText} placeholder="15 € par personne, gratuit pour les enfants" {...bind('priceText')} />
              </div>
              <DescriptionField label="Description" html={publicDescriptionHtml} editor={editor} onChange={(publicDescription) => set({ publicDescription })} />
              <PhotoField label={LABELS.image} hint="JPG, PNG ou WebP, de préférence en paysage." accept="image/*" current={imageUrl} file={data.image} error={errors.image} onFile={(image) => set({ image })} />
              <TextField type="url" label={LABELS.videoUrl} placeholder="https://www.youtube.com/watch?v=…" hint="Affichée sous la description." {...bind('videoUrl')} />
              {publishedPath ? (
                <p className="ui-body">
                  Adresse : <code>{publishedPath}</code> <span className="ui-muted">(figée depuis la publication)</span>
                </p>
              ) : (
                <TextField label={LABELS.slug} hint="La fin de l’adresse /evenements/… Vide, elle vient du nom et du mois. Figée une fois publié." autoComplete="off" {...bind('slug')} />
              )}
            </FormSection>
          </>
        )
      }}
    </RecordForm>
  )
}
