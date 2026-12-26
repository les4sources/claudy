import { router, usePage } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { camelKeys, FORM_PATH, splitQuote, storage, useEstimate } from '../../../components/retreats/api'
import { change, datesReady, EMPTY_CONTACT, findFormula, initialChoices, settle } from '../../../components/retreats/choices'
import { Stepper } from '../../../components/retreats/parts'
import { StepContact } from '../../../components/retreats/StepContact'
import { StepProgram } from '../../../components/retreats/StepProgram'
import { StepStay } from '../../../components/retreats/StepStay'
import type { Catalog, ContactFields, StayChoices } from '../../../components/retreats/types'

type Props = {
  catalog: Catalog
  referral: string | null
  // Le formulaire rouvert depuis un devis (`?devis=`).
  saved?: { token: string; choices: Partial<StayChoices & ContactFields> } | null
}

const STEPS = ['dates', 'programme', 'coordonnees']

const LOST = "Votre demande n'est pas partie. Vérifiez votre connexion et réessayez, ou appelez Malau au +32 (0)490 46 77 10."

// Formulaire public des mises au vert, en trois étapes (Michael, 2026-12-22).
// L'étape est dans l'adresse (`?etape=`) : le bouton Précédent fait ce qu'on
// attend, et la saisie est gardée dans l'onglet.
export default function RetreatForm({ catalog, referral, saved: fromQuote }: Props) {
  const page = usePage()
  // Un devis qu'on rouvre remplace la saisie de l'onglet, une seule fois : ce
  // qu'on corrige ensuite survit au rechargement.
  const [start] = useState(() => {
    const kept = storage.load()
    return fromQuote && kept.quote !== fromQuote.token ? splitQuote<StayChoices, ContactFields>(fromQuote.token, fromQuote.choices, EMPTY_CONTACT) : kept
  })
  const quote = start.quote ?? null
  const [stay, setStay] = useState<StayChoices>(() => {
    const saved = start.stay
    const initial = initialChoices(catalog)
    return saved ? settle({ ...initial, ...saved }, catalog) : initial
  })
  const [contact, setContact] = useState<ContactFields>(() => ({ ...EMPTY_CONTACT, ...start.contact }))
  const [sending, setSending] = useState<'' | 'request' | 'quote'>('')
  const [lost, setLost] = useState(false)
  useEffect(() => storage.save({ stay, contact, quote }), [stay, contact, quote])

  const ready = datesReady(stay)
  const asked = new URLSearchParams(page.url.split('?')[1]).get('etape') ?? 'dates'
  const step = ready && STEPS.includes(asked) ? asked : 'dates'
  const { estimate, state } = useEstimate(FORM_PATH, stay, step, step !== 'dates')

  const goTo = (next: string) => {
    const query = new URLSearchParams({ ...(next !== 'dates' && { etape: next }), ...(referral && { ref: referral }) }).toString()
    router.push({ url: `${FORM_PATH}${query && `?${query}`}`, preserveState: true })
  }
  const update = (patch: Partial<StayChoices>) => setStay((current) => change(current, patch, catalog))

  const send = (kind: 'request' | 'quote') =>
    router.post(kind === 'quote' ? `${FORM_PATH}/devis` : FORM_PATH, { choices: { ...stay, ...contact, referral, quote } }, {
      preserveState: 'errors',
      preserveScroll: 'errors',
      onStart: () => {
        setSending(kind)
        setLost(false)
      },
      onFinish: () => setSending(''),
      // Ni connexion ni réponse lisible : la saisie reste, on le dit sur la page.
      onNetworkError: () => {
        setLost(true)
        return false
      },
      onHttpException: () => {
        setLost(true)
        return false
      },
      // Le refus peut concerner le haut du formulaire (dates, gîte).
      onError: () => window.setTimeout(() => document.querySelector('[role="alert"], [aria-invalid="true"]')?.scrollIntoView({ block: 'center' }), 0),
    })

  return (
    <main className={`mav${step === 'programme' ? ' is-wide' : ''}`}>
      <Stepper current={STEPS.indexOf(step) + 1} />
      {step === 'dates' && <StepStay catalog={catalog} choices={stay} update={update} ready={ready} onNext={() => goTo('programme')} />}
      {step === 'programme' && (
        <StepProgram
          catalog={catalog} choices={stay} update={update} estimate={estimate} estimateState={state}
          onNext={() => goTo('coordonnees')} onBack={() => goTo('dates')}
        />
      )}
      {step === 'coordonnees' && (
        <StepContact
          catalog={catalog} contact={contact} update={(patch) => setContact((current) => ({ ...current, ...patch }))}
          errors={{ ...camelKeys(page.props.errors as Record<string, string>), ...(lost && { base: LOST }) }} estimate={estimate}
          overnight={findFormula(catalog, stay.formula).nights > 0} sending={sending} onSend={send}
          onBack={(target = 'programme') => goTo(target)}
        />
      )}
    </main>
  )
}
