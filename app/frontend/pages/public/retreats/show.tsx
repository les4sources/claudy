import { router, usePage } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { FORM_PATH, loadSaved, save, useEstimate } from '../../../components/retreats/api'
import { change, datesReady, EMPTY_CONTACT, findFormula, initialChoices, settle } from '../../../components/retreats/choices'
import { Stepper } from '../../../components/retreats/parts'
import { StepContact } from '../../../components/retreats/StepContact'
import { StepProgram } from '../../../components/retreats/StepProgram'
import { StepStay } from '../../../components/retreats/StepStay'
import type { Catalog, ContactFields, StayChoices } from '../../../components/retreats/types'

type Props = { catalog: Catalog; referral: string | null }

const STEPS = ['dates', 'programme', 'coordonnees']

const LOST = "Votre demande n'est pas partie. Vérifiez votre connexion et réessayez, ou appelez Malau au +32 (0)490 46 77 10."

// Formulaire public des mises au vert, en trois étapes (Michael, 2026-12-22).
// L'étape est dans l'adresse (`?etape=`) : le bouton Précédent fait ce qu'on
// attend, et la saisie est gardée dans l'onglet.
export default function RetreatForm({ catalog, referral }: Props) {
  const page = usePage()
  const [stay, setStay] = useState<StayChoices>(() => {
    const saved = loadSaved().stay
    const initial = initialChoices(catalog)
    return saved ? settle({ ...initial, ...saved }, catalog) : initial
  })
  const [contact, setContact] = useState<ContactFields>(() => ({ ...EMPTY_CONTACT, ...loadSaved().contact }))
  const [sending, setSending] = useState(false)
  const [lost, setLost] = useState(false)
  useEffect(() => save({ stay, contact }), [stay, contact])

  const ready = datesReady(stay)
  const asked = new URLSearchParams(page.url.split('?')[1]).get('etape') ?? 'dates'
  const step = ready && STEPS.includes(asked) ? asked : 'dates'
  const { estimate, state } = useEstimate(stay, step, step !== 'dates')

  const goTo = (next: string) => {
    const query = new URLSearchParams({ ...(next !== 'dates' && { etape: next }), ...(referral && { ref: referral }) }).toString()
    router.push({ url: `${FORM_PATH}${query && `?${query}`}`, preserveState: true })
  }
  const update = (patch: Partial<StayChoices>) => setStay((current) => change(current, patch, catalog))

  const send = () =>
    router.post(FORM_PATH, { choices: { ...stay, ...contact, referral } }, {
      preserveState: 'errors',
      preserveScroll: 'errors',
      onStart: () => {
        setSending(true)
        setLost(false)
      },
      onFinish: () => setSending(false),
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

// Rails nomme ses champs en snake_case (`billing_vat`), la page en camelCase.
const camelKeys = (errors: Record<string, string> = {}) =>
  Object.fromEntries(Object.entries(errors).map(([key, message]) => [key.replace(/_(\w)/g, (_, letter: string) => letter.toUpperCase()), message]))
