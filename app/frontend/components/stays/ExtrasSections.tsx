// Ce qui s'ajoute au séjour : services annexes, cautions, Pizza Party, bar.
import { useCallback, useEffect, useState } from 'react'

import { centsToInput } from '../../utils/money'
import { Button, CheckboxField, MoneyField, Notice, SearchableSelect, Skeleton, Status, TextField } from '../ui'
import { Act, ActForm, Item, Items, Reveal, Section, Total } from './parts'
import { explain, fetchJson } from './sheet'
import type { Party, PartyCandidate, Services, Sheet } from './types'

export function ServicesSection({ services }: { services: Services }) {
  return (
    <Section title="Services annexes" meta={services.total && <Total>{services.total}</Total>}>
      {services.lines.length > 0 ? (
        <Items>
          {services.lines.map((line) => (
            <Item key={line.id} icon="sliders" title={line.label} amount={line.amount}>
              <div className="ui-sd-item-act">
                <Act url={line.url} method="delete" variant="ghost" confirm={{ title: `Retirer « ${line.label} » du séjour ?`, confirmLabel: 'Retirer du séjour', danger: true }}>
                  Retirer
                </Act>
              </div>
            </Item>
          ))}
        </Items>
      ) : (
        <p className="ui-empty">Aucun service annexe.</p>
      )}
      <Reveal label="Ajouter un service">{(close) => <NewService services={services} onDone={close} />}</Reveal>
    </Section>
  )
}

// Choisir un service du catalogue remplit le libellé et le montant, toujours
// modifiables ; une ligne libre se tape directement.
function NewService({ services, onDone }: { services: Services; onDone: () => void }) {
  const [service, setService] = useState('')
  const [label, setLabel] = useState('')
  const [amount, setAmount] = useState('')
  const choose = (id: string) => {
    setService(id)
    const chosen = services.catalogue.find((entry) => String(entry.value) === id)
    if (!chosen) return
    setLabel(chosen.name)
    if (chosen.amountCents !== null) setAmount(centsToInput(chosen.amountCents))
  }
  return (
    <ActForm url={services.url} data={() => ({ stay_service_line: { service_id: service, label, amount } })} submit="Ajouter au séjour" onDone={onDone}>
      {services.catalogue.length > 0 && (
        <div className="ui-pay-wide">
          <SearchableSelect
            label="Service du catalogue (facultatif)"
            placeholder="Chercher un service…"
            options={services.catalogue}
            value={service}
            onChange={choose}
            clearable
          />
        </div>
      )}
      <TextField label="Libellé" required placeholder="Prêt d’un set de disc-golf" value={label} onChange={(event) => setLabel(event.target.value)} />
      <MoneyField label="Montant" required value={amount} onChange={(event) => setAmount(event.target.value)} />
    </ActForm>
  )
}

export function CautionsSection({ cautions }: { cautions: Sheet['cautions'] }) {
  return (
    <Section title="Cautions" meta={<span className="ui-sd-meta">Hors total</span>}>
      {cautions.items.length > 0 ? (
        <Items>
          {cautions.items.map((caution) => (
            <Item key={caution.id} icon="wallet" title={caution.label} detail={caution.notes} statuses={[caution.status]} amount={caution.amount}>
              <div className="ui-sd-item-act">
                {caution.held && (
                  <Act url={caution.url} data={{ step: 'returned' }} icon="check">
                    Marquer rendue
                  </Act>
                )}
                {!caution.received && (
                  <>
                    <Act url={caution.url} data={{ step: 'cash' }}>
                      Reçue en espèces
                    </Act>
                    <Act url={caution.url} data={{ step: 'bank_transfer' }}>
                      Reçue par virement
                    </Act>
                  </>
                )}
                {caution.received ? (
                  <Act url={caution.url} data={{ step: 'back' }} variant="ghost" title="Revenir à l’étape précédente">
                    Revenir en arrière
                  </Act>
                ) : (
                  <Act url={caution.url} method="delete" variant="ghost" confirm={{ title: `Retirer la caution « ${caution.label} » ?`, confirmLabel: 'Retirer la caution', danger: true }}>
                    Retirer
                  </Act>
                )}
              </div>
            </Item>
          ))}
        </Items>
      ) : (
        <p className="ui-empty">Aucune caution.</p>
      )}
      <Reveal label="Ajouter une caution">{(close) => <NewCaution url={cautions.url} onDone={close} />}</Reveal>
    </Section>
  )
}

function NewCaution({ url, onDone }: { url: string; onDone: () => void }) {
  const [label, setLabel] = useState('')
  const [amount, setAmount] = useState('')
  const [notes, setNotes] = useState('')
  return (
    <ActForm url={url} data={() => ({ stay_caution: { label, amount, notes } })} submit="Ajouter la caution" onDone={onDone}>
      <TextField label="Libellé" required placeholder="Matériel de disc-golf" value={label} onChange={(event) => setLabel(event.target.value)} />
      <MoneyField label="Montant" required value={amount} onChange={(event) => setAmount(event.target.value)} />
      <div className="ui-pay-wide">
        <TextField label="Note (facultatif)" value={notes} onChange={(event) => setNotes(event.target.value)} />
      </div>
    </ActForm>
  )
}

export function PartySection({ parties }: { parties: Sheet['parties'] }) {
  return (
    <Section
      title="Pizza Party"
      meta={
        parties.syncUrl && (
          <Act url={parties.syncUrl} method="post" variant="ghost">
            Actualiser
          </Act>
        )
      }
    >
      {parties.items.length > 0 ? (
        <Items>
          {parties.items.map((party) => (
            <PartyItem key={party.id} party={party} />
          ))}
        </Items>
      ) : (
        <p className="ui-empty">Aucune Pizza Party rattachée.</p>
      )}
      {parties.configured ? (
        <Reveal label="Rattacher une Pizza Party">{(close) => <Candidates url={parties.url} onDone={close} />}</Reveal>
      ) : (
        <p className="ui-hint">Connexion à Tranches de Vie non configurée.</p>
      )}
    </Section>
  )
}

function PartyItem({ party }: { party: Party }) {
  return (
    <Item icon="utensils" title={party.label} detail={party.number} statuses={[party.status]} amount={party.amount}>
      <div className="ui-sd-item-act">
        {party.active && (
          <Act
            url={party.url}
            data={{ paid_with_stay: party.paidWithStay ? '0' : '1' }}
            title={
              party.paidWithStay
                ? 'Payée sur Tranches de Vie : son paiement entre dans l’encaissé quand elle y est payée'
                : 'Comprise dans un paiement du séjour : pas de paiement Tranches de Vie dans l’encaissé'
            }
          >
            {party.paidWithStay ? 'Réglée à part' : 'Réglée avec le séjour'}
          </Act>
        )}
        <Act
          url={party.url}
          method="delete"
          variant="ghost"
          confirm={{ title: 'Détacher cette Pizza Party ?', text: 'Son paiement sera retiré de l’encaissé.', confirmLabel: 'Détacher', danger: true }}
        >
          Détacher
        </Act>
        {party.adminUrl && (
          <a className="ui-sd-link" href={party.adminUrl} target="_blank" rel="noopener">
            Voir sur Tranches de Vie
          </a>
        )}
      </div>
    </Item>
  )
}

// Demandées au clic seulement : inutile d'appeler Tranches de Vie à chaque
// ouverture de la fiche.
function Candidates({ url, onDone }: { url: string; onDone: () => void }) {
  const [state, setState] = useState<'loading' | { error: string | null; candidates: PartyCandidate[] }>('loading')
  const load = useCallback(async () => {
    setState('loading')
    try {
      setState((await fetchJson<{ error: string | null; candidates: PartyCandidate[] }>(url)).body)
    } catch (error) {
      setState({ error: explain(error), candidates: [] })
    }
  }, [url])
  useEffect(() => void load(), [load])

  if (state === 'loading') return <Skeleton label="Je cherche les Pizza Parties…" />
  if (state.error) {
    return (
      <Notice
        tone="no"
        action={
          <Button small onClick={load}>
            Réessayer
          </Button>
        }
      >
        <p>{state.error}</p>
      </Notice>
    )
  }
  if (state.candidates.length === 0) return <p className="ui-empty">Aucune Pizza Party sur cette période.</p>
  return (
    <Items>
      {state.candidates.map((candidate) => (
        <Candidate key={candidate.externalId} url={url} candidate={candidate} onDone={onDone} />
      ))}
    </Items>
  )
}

function Candidate({ url, candidate, onDone }: { url: string; candidate: PartyCandidate; onDone: () => void }) {
  const [withStay, setWithStay] = useState(false)
  return (
    <Item icon="utensils" title={candidate.title} detail={candidate.customer} amount={candidate.amount}>
      {!candidate.paid && <Status kind="wait" label="Pas encore payée" />}
      {candidate.attached ? (
        <Status kind="off" label={candidate.attached} />
      ) : (
        <ActForm url={url} data={() => ({ external_id: candidate.externalId, paid_with_stay: withStay ? '1' : '0' })} submit="Rattacher" onDone={onDone} className="ui-pay-form is-tight">
          <div className="ui-pay-wide">
            <CheckboxField label="Réglée avec le séjour (déjà dans un paiement)" checked={withStay} onChange={(event) => setWithStay(event.target.checked)} />
          </div>
        </ActForm>
      )}
    </Item>
  )
}

export function BarSection({ bar }: { bar: Sheet['bar'] }) {
  return (
    <Section title="Bar" meta={bar.total && <Total>{bar.total}</Total>}>
      {bar.lines.length > 0 ? (
        <dl className="ui-sd-money">
          {bar.lines.map((line) => (
            <div key={line.id}>
              <dt>{line.label}</dt>
              <dd>{line.amount}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <p className="ui-empty">Aucune consommation au bar.</p>
      )}
      {bar.photos > 0 && <p className="ui-hint">{bar.photos > 1 ? `${bar.photos} photos de la feuille jointes` : '1 photo de la feuille jointe'}</p>}
      <div className="ui-sd-add">
        <Button small icon="pencil" href={bar.url}>
          {bar.lines.length > 0 ? 'Modifier la feuille de bar' : 'Encoder la feuille de bar'}
        </Button>
      </div>
    </Section>
  )
}
