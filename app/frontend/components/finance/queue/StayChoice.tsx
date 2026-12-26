import type { VisitOptions } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'
import { Button, MoneyField, SearchableSelect } from '../../ui'
import type { StayChoices } from './types'

// Rapprocher d'un séjour choisi à la main (Michael, 2026-10-19), quand la
// piste manque ou se trompe. Le montant suit le séjour choisi : ce qu'il attend
// encore quand c'est moins que la ligne, sinon toute la ligne.
export function StayChoice({ stays, visit = {} }: { stays: StayChoices; visit?: Omit<VisitOptions, 'method' | 'data'> }) {
  const amountOf = (id: string) => centsToInput(stays.options.find((stay) => stay.value === id)?.amountCents ?? stays.remainingCents)
  const [stayId, setStayId] = useState(stays.proposedId)
  const [amount, setAmount] = useState(amountOf(stays.proposedId))
  const [sending, setSending] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (sending || isUnreadable(amount)) return
    router.post(
      stays.url,
      { stay_id: stayId, amount: centsToInput(toCents(amount)) },
      { ...keep, ...visit, onStart: () => setSending(true), onFinish: () => setSending(false) },
    )
  }

  return (
    <form className="ui-bk-choice" onSubmit={submit} aria-label="Rapprocher d’un séjour">
      <h3 className="ui-h3">Rapprocher d’un séjour</h3>
      <p className="ui-hint">
        Le montant est ventilé selon le devis du séjour ; s’il couvre toute la ligne, elle est comptabilisée, sinon le reste s’affecte ensuite à la main
        (le bar, par exemple).
        {stays.proposedId && ` Le séjour #${stays.proposedId} est proposé d’après la communication, l’IBAN, le nom ou le montant.`}
      </p>
      {stays.options.length === 0 ? (
        <p className="ui-empty">Aucun séjour non annulé autour de cette date.</p>
      ) : (
        <div className="ui-bk-pick">
          <SearchableSelect
            label="Séjour"
            required
            options={stays.options}
            value={stayId}
            placeholder="Numéro ou nom du client…"
            onChange={(id) => {
              setStayId(id)
              setAmount(amountOf(id))
            }}
          />
          <MoneyField label="Montant" value={amount} onChange={(event) => setAmount(event.target.value)} />
          <Button small type="submit" loading={sending}>
            Ventiler ce séjour
          </Button>
        </div>
      )}
    </form>
  )
}
