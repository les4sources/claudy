// Créer ou modifier un séjour (`StaysController#new` et `#edit`,
// `Stays::FormProps`). Toute la saisie vit ici, en un seul état : un refus de
// Rails n'en perd rien. À chaque changement, Rails renvoie les nuits libres, les
// créneaux d'activité et le devis (`Stays::FormLive`).
import { router } from '@inertiajs/react'
import { useEffect, useMemo, useRef, useState, type FormEvent } from 'react'

import { centsToInput } from '../../../utils/money'
import { DescriptionField } from '../../settings/fields'
import { Button, Card, CheckboxField, ChoiceField, FormErrors, Status, UnsavedGuard } from '../../ui'
import { fetchJson } from '../sheet'
import { ClientSection } from './ClientSection'
import { ActivitiesSection, MealsSection, TerraceSection } from './ExtrasSections'
import { LodgingSection } from './LodgingSection'
import { check, composition, start, toParams, withPlatform } from './model'
import { LinenSection, OutdoorSection } from './OutdoorSection'
import { Rail } from './Rail'
import { SpacesSection } from './SpacesSection'
import { StaySection } from './StaySection'
import type { Errors, Live, StayFormProps, Values } from './types'

const LABELS = {
  base: 'Le séjour',
  customer: 'Client',
  organizationName: 'Nom de l’organisation',
  departureDate: 'Départ',
  lodgingId: 'Gîte',
  priceOverride: 'Montant demandé',
  initialAmount: 'Montant du paiement',
  kind: 'Type de repas',
  people: 'Nombre de personnes',
  date: 'Date',
}
const label = (key: string) => (key.startsWith('halls.') ? 'Espace' : undefined)

export function StayForm({ initial, live: firstLive, options, rates, editor, urls, returnTo: firstReturn, stay, copy }: StayFormProps) {
  const creating = !stay
  const [first] = useState(() => start(initial, centsToInput(initial.priceOverrideCents)))
  const [values, setValues] = useState(first)
  const [errors, setErrors] = useState<Errors>({})
  const [sending, setSending] = useState(false)
  // Après un refus, la page revient sans savoir d'où l'on venait.
  const [back] = useState({ to: firstReturn, href: urls.back })
  const { live, stale } = useLive(values, firstLive, urls.quote, stay?.id, options.extra?.id)
  const dirty = useMemo(() => JSON.stringify(values) !== JSON.stringify(first), [values, first])

  const set = (change: Partial<Values>) => {
    setValues((current) => ({ ...current, ...change }))
    setErrors((current) => (Object.keys(current).length > 0 ? {} : current))
  }
  const submit = (event: FormEvent) => {
    event.preventDefault()
    const found = check(values)
    setErrors(found)
    if (Object.keys(found).length > 0) return
    const deposit = live.quote ? centsToInput(live.quote.depositCents) : ''
    router.visit(urls.submit, {
      method: creating ? 'post' : 'patch',
      data: { stay: toParams(values, { extraId: options.extra?.id, deposit, creating }), ...(back.to && { return_to: back.to }) },
      preserveState: true,
      preserveScroll: true,
      onStart: () => setSending(true),
      onError: (refused) => setErrors(refused as Errors),
      onFinish: () => setSending(false),
    })
  }
  // Une copie s'ouvre sans dates ; dès l'arrivée choisie, Rails y recale toute
  // la composition (Michael, 2026-12-14).
  const retime = copy && !copy.dated ? (date: string) => /^2\d{3}-/.test(date) && router.visit(`${copy.url}&arrival_date=${date}`, { preserveState: false }) : undefined

  const part = { values, set, errors, options }
  const labels = { ...LABELS, ...Object.fromEntries(Object.keys(errors).flatMap((key) => (label(key) ? [[key.split('.').pop(), label(key)]] : []))) }
  return (
    <form className="ui-sf" onSubmit={submit} noValidate>
      <UnsavedGuard dirty={dirty && !sending} />
      <div className="ui-sf-main">
        <FormErrors errors={errors} labels={labels} />
        <ClientSection {...part} url={urls.customers} origin={stay?.origin} />
        <StaySection {...part} onArrival={retime} />
        <Card title="Composition" sub="Ouvre ce dont le séjour a besoin. Le reste peut rester vide.">
          <div className="ui-sf-secs">
            <LodgingSection {...part} live={live} />
            <SpacesSection {...part} />
            <OutdoorSection {...part} rates={rates} />
            <LinenSection {...part} rates={rates} />
            <ActivitiesSection {...part} live={live} />
            <MealsSection {...part} />
            <TerraceSection {...part} rate={rates.terrace} />
          </div>
        </Card>
        <Card title="Suivi">
          <div className="ui-form">
            {stay?.canceled ? (
              <div className="ui-field">
                <span className="ui-label">Statut</span>
                <Status {...stay.status} />
                <p className="ui-hint">Pour le remettre en attente, ouvre sa fiche et choisis « Réactiver le séjour ».</p>
              </div>
            ) : (
              <ChoiceField label="Statut" options={options.statuses} value={values.status} onChange={(status) => set({ status })} />
            )}
            <div className="ui-form-row">
              <ChoiceField label="Plateforme" options={options.platforms} value={values.platform} hint="Gardée seulement si le séjour a un hébergement." onChange={(platform) => set(withPlatform(values.source, platform))} />
              <ChoiceField label="Canal" options={options.sources} value={values.source} onChange={(source) => set({ source })} />
            </div>
            <CheckboxField
              label="Enregistrer même si ce n’est plus libre"
              hint="Pour un surbooking voulu, ou un séjour noté après coup."
              checked={values.forceAvailability}
              onChange={({ target }) => set({ forceAvailability: target.checked })}
            />
          </div>
        </Card>
        <Card title="Notes">
          <div className="ui-form">
            <DescriptionField label="Pour l’équipe, jamais visible du client" html={first.internalNotes} editor={editor} onChange={(internalNotes) => set({ internalNotes })} />
            <DescriptionField label="Pour le client, sur la page de son séjour" html={first.publicNotes} editor={editor} onChange={(publicNotes) => set({ publicNotes })} />
          </div>
        </Card>
      </div>
      <Rail {...part} live={live} stale={stale} creating={creating}>
        <div className="ui-sf-act">
          <Button type="submit" variant="primary" loading={sending}>
            {creating ? 'Créer le séjour' : 'Enregistrer'}
          </Button>
          <Button variant="ghost" href={back.href}>
            Annuler
          </Button>
        </div>
      </Rail>
    </form>
  )
}

function useLive(values: Values, first: Live, url: string, stayId?: number, extraId?: number) {
  const [live, setLive] = useState(first)
  const [stale, setStale] = useState(false)
  const wanted = JSON.stringify(composition(values, extraId))
  const asked = useRef(wanted)

  useEffect(() => {
    if (wanted === asked.current) return setStale(false)
    let current = true
    setStale(true)
    const timer = window.setTimeout(async () => {
      try {
        const { status, body } = await fetchJson<Live>(url, 'post', { stay: JSON.parse(wanted), exclude_stay_id: stayId })
        if (!current || status !== 200) return
        asked.current = wanted
        setLive(body)
      } catch {
        // Coupure : on garde le dernier devis, le prochain changement redemande.
      } finally {
        if (current) setStale(false)
      }
    }, 300)
    return () => {
      current = false
      window.clearTimeout(timer)
    }
  }, [wanted, url, stayId])

  // Les nuits libres d'avant ne disent rien des nouvelles dates.
  const sameDates = (live.arrivalDate ?? '') === values.arrivalDate && (live.departureDate ?? '') === values.departureDate
  return { live: sameDates ? live : { ...live, freeNights: {}, roomsFree: null }, stale }
}
