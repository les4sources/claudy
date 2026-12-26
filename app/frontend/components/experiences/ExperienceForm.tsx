// Le formulaire d'une activité, le même à la création et à la modification.
// Données : `Experiences::FormProps`.
import { Link, useForm } from '@inertiajs/react'
import { useMemo, type FormEvent } from 'react'

import { centsToInput, formatCents, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import {
  Button,
  FileField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  PeoplePicker,
  RichTextEditor,
  SearchableSelect,
  TextField,
  UnsavedGuard,
  type AvatarPerson,
  type EditorUrls,
  type SelectOption,
} from '../ui'

export type ExperienceFormData = {
  experience: {
    id: number | null
    name: string
    summary: string
    descriptionHtml: string
    photoUrl: string | null
    fixedPriceCents: number | null
    priceCents: number | null
    minimumPriceCents: number | null
    minParticipants: string
    maxParticipants: string
    duration: string
    durationHours: string
    teamId: string
    carrierHourlyRateCents: number | null
    carrierHumanIds: number[]
    slug: string
  }
  // Publiée, son adresse est figée.
  publishedPath: string | null
  people: (AvatarPerson & { id: number; account: boolean })[]
  teams: SelectOption[]
  generalHourlyCents: number
  editor: EditorUrls
  urls: { submit: string; back: string; index: string }
}

const LABELS = {
  base: 'L’activité',
  name: 'Nom de l’activité',
  photo: 'Photo',
  fixedPrice: 'Forfait',
  price: 'Prix par participant',
  minimumPrice: 'Montant minimum',
  minParticipants: 'Participants, au moins',
  maxParticipants: 'Participants, au plus',
  durationHours: 'Durée en heures',
  carriers: 'Qui la porte',
  carrierHourlyRate: 'Tarif horaire du porteur',
  slug: 'Adresse sur le site',
}

const MONEY = ['fixedPrice', 'price', 'minimumPrice', 'carrierHourlyRate'] as const

// « 2,5 » s'écrit comme on le dit ; Rails attend « 2.5 ».
const decimal = (text: string) => text.trim().replace(',', '.')
const amount = (text: string) => {
  const cents = toCents(text)
  return cents === null ? '' : (cents / 100).toFixed(2)
}

export function ExperienceForm({ experience, publishedPath, people, teams, generalHourlyCents, editor, urls }: ExperienceFormData) {
  const form = useForm({
    name: experience.name,
    summary: experience.summary,
    description: experience.descriptionHtml,
    photo: null as File | null,
    fixedPrice: centsToInput(experience.fixedPriceCents),
    price: centsToInput(experience.priceCents),
    minimumPrice: centsToInput(experience.minimumPriceCents),
    minParticipants: experience.minParticipants,
    maxParticipants: experience.maxParticipants,
    duration: experience.duration,
    durationHours: experience.durationHours,
    teamId: experience.teamId,
    carrierHourlyRate: centsToInput(experience.carrierHourlyRateCents),
    carriers: experience.carrierHumanIds,
    slug: experience.slug,
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  type Field = keyof typeof data

  const set = <F extends Field>(field: F, value: (typeof data)[F]) => {
    form.setData((values) => ({ ...values, [field]: value }))
    form.clearErrors(field, 'base' as never)
  }
  const bind = (field: Exclude<Field, 'photo' | 'carriers'>) => ({
    value: data[field],
    error: errors[field],
    onChange: (event: { target: { value: string } }) => set(field, event.target.value),
  })

  const preview = useMemo(() => (data.photo ? URL.createObjectURL(data.photo) : experience.photoUrl), [data.photo, experience.photoUrl])
  const accountless = people.filter((person) => data.carriers.includes(person.id) && !person.account)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const found: Partial<Record<Field, string>> = {}
    if (!data.name.trim()) found.name = 'Donne un nom à l’activité.'
    MONEY.filter((field) => isUnreadable(data[field])).forEach((field) => (found[field] = UNREADABLE_AMOUNT))
    if (!data.fixedPrice.trim()) found.fixedPrice = 'Écris un montant, 0 s’il n’y a pas de forfait.'
    if (!data.price.trim()) found.price = 'Écris un montant, 0 si le forfait suffit.'
    if (!(Number(data.minParticipants) > 0)) found.minParticipants = 'Écris un nombre, à partir de 1.'
    if (data.durationHours.trim() && !(Number(decimal(data.durationHours)) > 0)) found.durationHours = 'Écris un nombre d’heures, comme « 2 » ou « 2,5 ».'
    if (data.carriers.length === 0) found.carriers = 'Choisis au moins une personne.'
    form.clearErrors()
    if (Object.keys(found).length > 0) return form.setError(found as never)

    form.transform((values) => ({
      experience: {
        name: values.name,
        summary: values.summary,
        description: values.description,
        fixed_price: amount(values.fixedPrice),
        price: amount(values.price),
        minimum_price: amount(values.minimumPrice),
        min_participants: values.minParticipants,
        max_participants: values.maxParticipants,
        duration: values.duration,
        duration_hours: decimal(values.durationHours),
        team_id: values.teamId,
        carrier_hourly_rate: amount(values.carrierHourlyRate),
        carrier_human_ids: values.carriers,
        ...(values.photo && { photo: values.photo }),
        ...(!publishedPath && { slug: values.slug }),
      },
    }))
    if (experience.id) form.patch(urls.submit, { preserveScroll: true })
    else form.post(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="L’activité" hint="Ce que les client·es lisent avant de réserver.">
          <TextField label={LABELS.name} {...bind('name')} />
          <TextField label="Résumé" hint="Une phrase, sous le nom de l’activité." {...bind('summary')} />
          <div className="ui-field">
            <span className="ui-label">Présentation</span>
            <RichTextEditor label="Présentation" initialHtml={experience.descriptionHtml} onChange={(html) => form.setData('description', html)} {...editor} />
          </div>
          <div className="ui-xp-photof">
            {preview && <img src={preview} alt="Photo de l’activité" />}
            <FileField label="Photo" hint="JPG, PNG ou GIF." accept="image/jpeg,image/png,image/gif" error={errors.photo} onFiles={([file]) => set('photo', file ?? null)} />
          </div>
        </FormSection>

        <FormSection title="Prix et groupe" hint="Le forfait et le prix par participant s’additionnent.">
          <div className="ui-xp-f3">
            <MoneyField label={LABELS.fixedPrice} {...bind('fixedPrice')} />
            <MoneyField label={LABELS.price} {...bind('price')} />
            <MoneyField label={LABELS.minimumPrice} hint="Facturé au moins ce montant, même pour un petit groupe. Vide : pas de minimum." {...bind('minimumPrice')} />
          </div>
          <div className="ui-xp-f3">
            <TextField label={LABELS.minParticipants} type="number" min={1} {...bind('minParticipants')} />
            <TextField label={LABELS.maxParticipants} type="number" min={1} hint="Vide : pas de limite." {...bind('maxParticipants')} />
          </div>
        </FormSection>

        <FormSection title="Durée">
          <div className="ui-xp-f3">
            <TextField label={LABELS.durationHours} inputMode="decimal" hint="1, 2 ou 2,5 : c’est la taille des créneaux, et ce qui paie le porteur." {...bind('durationHours')} />
            <TextField label="Durée affichée" hint="Montrée aux client·es, par exemple « une demi-journée »." {...bind('duration')} />
          </div>
        </FormSection>

        <FormSection title="Qui la porte" hint="Plusieurs personnes ? Il faudra dire, pour chaque réservation, qui l’anime. C’est cette personne qui est rémunérée.">
          <div className="ui-field">
            <PeoplePicker label="Porteur·euses" multiple people={people} selected={data.carriers} onChange={(ids) => set('carriers', ids)} />
            {errors.carriers && <p className="ui-error">{errors.carriers}</p>}
            <p className="ui-hint">
              {accountless.length > 0
                ? `Compte à créer pour ${accountless.map((person) => person.name).join(', ')}, qui gérera ainsi ses disponibilités.`
                : 'Seules les personnes qui ont une adresse email sont proposées.'}
            </p>
          </div>
          <div className="ui-xp-f3">
            <SearchableSelect label="Pôle" options={teams} value={data.teamId} clearable placeholder="Aucun pôle" hint="Il porte la charge de la rémunération." onChange={(value) => set('teamId', value)} />
            <MoneyField label={LABELS.carrierHourlyRate} hint={`Vide : le tarif général de ${formatCents(generalHourlyCents)}/h, réglé dans Paramètres › Tarifs.`} {...bind('carrierHourlyRate')} />
          </div>
        </FormSection>

        <FormSection title="Sur le site">
          {publishedPath ? (
            <p>
              Adresse : <code>{publishedPath}</code> <span className="ui-muted">(figée depuis la publication)</span>
            </p>
          ) : (
            <TextField label={LABELS.slug} hint="La fin de l’adresse /catalogue/… Vide, elle vient du nom. Figée une fois l’activité publiée." {...bind('slug')} />
          )}
        </FormSection>

        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            {experience.id ? 'Enregistrer' : 'Ajouter l’activité'}
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.back}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
