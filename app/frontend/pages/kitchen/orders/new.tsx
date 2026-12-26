// Noter une demande de repas : UN séjour (ou « pour qui », quand il n'existe pas
// encore), N prestations, chacune avec son type, ses services et son statut.
// Rendu par `Kitchen::OrdersController#new`.
import { Head, Link, useForm } from '@inertiajs/react'
import { useRef, type FormEvent } from 'react'

import { blankPrestation, estimate, problems, toBlock, type Prestation } from '../../../components/kitchen/prestation'
import { PrestationFields } from '../../../components/kitchen/PrestationFields'
import { StaySearch } from '../../../components/kitchen/StaySearch'
import type { OrderFormData, StayChoice } from '../../../components/kitchen/types'
import { Button, Card, ChoiceField, FormActions, FormErrors, FormSection, Money, PageHeader, TextField, UnsavedGuard } from '../../../components/ui'

const LABELS = { base: 'La demande', kind: 'Type', people: 'Convives', unitPrice: 'Prix par personne', stay: 'Séjour' }

export default function New({ stay, contactLabel, origin, options, gouterCents, trioCents, urls }: OrderFormData) {
  const form = useForm({
    stay: stay as StayChoice | null,
    // « Pas encore de séjour » : on note pour qui, en toutes lettres.
    noStay: contactLabel !== '',
    contactLabel,
    origin,
    prestations: [blankPrestation(0)] as Prestation[],
  })
  const nextKey = useRef(1)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const rates = { kinds: options.kinds, gouterCents, trioCents }
  const chosen = data.noStay ? null : data.stay
  const days = chosen?.days ?? []
  const totals = data.prestations.map((prestation) => estimate(prestation, days, rates))
  const services = totals.reduce((sum, total) => sum + total.services, 0)

  const change = (index: number, patch: Partial<Prestation>) => {
    form.setData('prestations', data.prestations.map((prestation, i) => (i === index ? { ...prestation, ...patch } : prestation)))
    form.clearErrors(...([...Object.keys(patch).map((field) => `prestations.${index}.${field}`), 'base'] as never[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const found = Object.assign(
      chosen || (data.noStay && data.contactLabel.trim()) ? {} : { stay: 'Choisis un séjour, ou dis pour qui est cette demande.' },
      ...data.prestations.map((prestation, index) => problems(prestation, `prestations.${index}.`)),
    )
    form.clearErrors()
    if (Object.keys(found).length > 0) return form.setError(found as never)
    form.transform((values) => ({
      meal_order: { stay_id: chosen?.id ?? '', contact_label: values.noStay ? values.contactLabel : '', origin: values.origin },
      // Numérotées, pas en tableau : Rails les lit par leur rang.
      prestations: Object.fromEntries(values.prestations.map((prestation, index) => [index, toBlock(prestation, days)])),
    }))
    form.post(urls.submit, { preserveScroll: true })
  }

  return (
    <>
      <Head title="Nouvelle demande" />
      <PageHeader
        crumbs={[{ label: 'Cuisine', href: urls.board }, { label: 'Nouvelle demande' }]}
        title="Nouvelle demande"
        phrase="Un apéro, un buffet et des repas pour le même séjour partent ensemble."
      />
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="Pour qui" hint="Le client du séjour. Pas encore de séjour ? Note son nom, tu la rattacheras plus tard.">
          {data.noStay ? (
            <div>
              <TextField
                label="Pour qui ?"
                placeholder="Nom du groupe, de la personne, de l’école…"
                autoComplete="off"
                autoFocus
                value={data.contactLabel}
                error={errors.stay}
                hint="Elle ne sera pas facturable tant qu’elle n’est pas rattachée à un séjour."
                onChange={(event) => form.setData('contactLabel', event.target.value)}
              />
              <Button small variant="ghost" onClick={() => form.setData('noStay', false)}>
                Choisir un séjour
              </Button>
            </div>
          ) : (
            <div>
              <StaySearch
                url={urls.staySearch}
                stay={data.stay}
                error={errors.stay}
                onChange={(next) => {
                  form.setData('stay', next)
                  form.clearErrors('stay' as never)
                }}
              />
              {!data.stay && (
                <Button small variant="ghost" onClick={() => form.setData('noStay', true)}>
                  Pas encore de séjour
                </Button>
              )}
              {data.stay && days.length === 0 && <p className="ui-hint">Ce séjour n’a pas ses deux dates : note une date et un moment par prestation.</p>}
            </div>
          )}
          <ChoiceField label="D’où vient la demande" options={options.origins} value={data.origin} onChange={(value) => form.setData('origin', value)} />
        </FormSection>

        <FormSection title="Prestations" hint="Chaque service coché devient une ligne, que la cuisine accepte ou refuse seule.">
          {data.prestations.map((prestation, index) => (
            <Card key={prestation.key} title={`Prestation ${index + 1}`}>
              <PrestationFields
                value={prestation}
                days={days}
                rates={rates}
                options={options}
                error={(field) => errors[`prestations.${index}.${field}`]}
                onChange={(patch) => change(index, patch)}
              />
              {data.prestations.length > 1 && (
                <FormActions>
                  <Button
                    small
                    variant="ghost"
                    icon="trash"
                    aria-label={`Retirer la prestation ${index + 1}`}
                    onClick={() => {
                      form.setData('prestations', data.prestations.filter((_, i) => i !== index))
                      form.clearErrors()
                    }}
                  >
                    Retirer
                  </Button>
                </FormActions>
              )}
            </Card>
          ))}
          <div className="ui-form-act">
            <Button icon="plus" onClick={() => form.setData('prestations', [...data.prestations, blankPrestation(nextKey.current++)])}>
              Ajouter une prestation
            </Button>
            {services > 0 && (
              <span aria-live="polite">
                {services} service{services > 1 ? 's' : ''} : <Money cents={totals.reduce((sum, total) => sum + total.cents, 0)} strong />
              </span>
            )}
          </div>
        </FormSection>

        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Créer la demande
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.board}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
