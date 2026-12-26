// La fusion de séjours en deux temps : lequel garder, puis ce que ça donnera.
// Tout vient de Rails (`Stays::MergeProps`), rien ne se calcule ici.
import { router } from '@inertiajs/react'
import { useEffect, useId, useState } from 'react'

import { Badge, Button, Dialog, Facts, Money, Notice, Skeleton, Status } from '../ui'
import { explain, fetchJson } from './sheet'
import type { StatusOf } from './types'

export type MergeUrls = { setup: string; preview: string; commit: string }

type Candidate = {
  id: number
  name: string
  email: string | null
  dates: string
  status: StatusOf
  origin: string
  composition: string
  notes: string[]
  totalCents: number
  payments: string
}

type Setup = { stays: Candidate[]; suggestedId: number | null; suggestedReason: string | null; differentCustomers: boolean }

type Preview = {
  target: { id: number; name: string | null; dates: string | null }
  groups: { label: string; items: { label: string; from: number | null; amountCents: number }[] }[]
  totalCents: number
  paidCents: number
  balanceCents: number
  sources: { id: number; name: string | null }[]
  warnings: string[]
  error: string | null
}

type Refusal = { error: string }

export function StayMergeDialog({
  urls,
  stayIds,
  returnUrl,
  open,
  onClose,
  onMerged,
}: {
  urls: MergeUrls
  stayIds: number[]
  // Où revenir après la fusion ; sinon l'agenda, au mois du séjour gardé.
  returnUrl?: string
  open: boolean
  onClose: () => void
  onMerged: () => void
}) {
  const [setup, setSetup] = useState<Setup | null>(null)
  const [target, setTarget] = useState<number | null>(null)
  const [preview, setPreview] = useState<Preview | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const ask = async <T,>(url: string, data: object) => {
    setBusy(true)
    setError(null)
    try {
      const { status, body } = await fetchJson<T | Refusal>(url, 'post', { stay_ids: stayIds, ...data })
      if (status < 400) return body as T
      // Refusée, la fusion renvoie l'aperçu du moment avec la raison.
      if ('totalCents' in (body as object)) setPreview(body as unknown as Preview)
      setError((body as Refusal).error)
    } catch (failure) {
      setError(explain(failure))
    } finally {
      setBusy(false)
    }
    return null
  }

  useEffect(() => {
    if (!open) return
    let gone = false
    setSetup(null)
    setPreview(null)
    ask<Setup>(urls.setup, {}).then((answer) => {
      if (gone || !answer) return
      setSetup(answer)
      setTarget(answer.suggestedId)
    })
    return () => {
      gone = true
    }
    // À l'ouverture seulement : la sélection ne change pas sous la fenêtre.
  }, [open])

  const show = async () => {
    const answer = await ask<Preview>(urls.preview, { target_id: target })
    if (answer) setPreview(answer)
  }

  const merge = async () => {
    const answer = await ask<{ redirect: string }>(urls.commit, { target_id: target, return_url: returnUrl })
    if (!answer) return
    onMerged()
    router.visit(answer.redirect)
  }

  return (
    <Dialog
      open={open}
      onClose={onClose}
      dirty={false}
      title={preview ? 'Aperçu de la fusion' : `Fusionner ${stayIds.length} séjours`}
      footer={
        preview ? (
          <>
            <Button small variant="primary" loading={busy} onClick={merge}>
              Fusionner
            </Button>
            <Button small onClick={() => setPreview(null)}>
              Garder un autre séjour
            </Button>
          </>
        ) : (
          <>
            <Button small variant="primary" loading={busy && setup !== null} disabled={target === null} onClick={show}>
              Voir l’aperçu
            </Button>
            <Button small onClick={onClose}>
              Annuler
            </Button>
          </>
        )
      }
    >
      <div className="ui-mrg">
        {error && <Notice tone="no">{error}</Notice>}
        {preview ? <PreviewStep preview={preview} /> : setup ? <SetupStep setup={setup} target={target} onTarget={setTarget} /> : !error && <Skeleton lines={5} />}
      </div>
    </Dialog>
  )
}

function SetupStep({ setup, target, onTarget }: { setup: Setup; target: number | null; onTarget: (id: number) => void }) {
  const name = useId()
  return (
    <>
      <p>Lequel garder ? Son client reste, tout le contenu des autres le rejoint.</p>
      {setup.differentCustomers && <Notice tone="todo">Les clients sont différents : seul celui du séjour gardé reste.</Notice>}
      {setup.stays.map((stay) => (
        <label key={stay.id} className="ui-mrg-c">
          <input type="radio" name={name} checked={stay.id === target} onChange={() => onTarget(stay.id)} />
          <span className="ui-mrg-m">
            <b>
              {stay.name} · #{stay.id}
            </b>
            <span>{stay.dates}</span>
            <small>{stay.composition}</small>
            <small>
              <Money cents={stay.totalCents} />, {stay.payments}
            </small>
            <small>{[stay.email, stay.origin].filter(Boolean).join(' · ')}</small>
            <span className="ui-cu-st">
              <Status {...stay.status} />
              {stay.id === setup.suggestedId && <Badge tone="yellow">Conseillé : {setup.suggestedReason}</Badge>}
              {stay.notes.map((note) => (
                <Badge key={note}>{note}</Badge>
              ))}
            </span>
          </span>
        </label>
      ))}
    </>
  )
}

function PreviewStep({ preview }: { preview: Preview }) {
  const { target, sources } = preview
  return (
    <>
      <p>
        <b>
          {target.name} · #{target.id}
        </b>
        <br />
        {target.dates}
      </p>
      {preview.warnings.map((warning) => (
        <Notice key={warning} tone="todo">
          {warning}
        </Notice>
      ))}
      {preview.groups.map((group) => (
        <section key={group.label} className="ui-mrg-g">
          <h3>{group.label}</h3>
          <ul>
            {group.items.map((item, index) => (
              <li key={index} className="ui-mrg-i">
                <span>
                  {item.label} {item.from && <small>depuis #{item.from}</small>}
                </span>
                <Money cents={item.amountCents} />
              </li>
            ))}
          </ul>
        </section>
      ))}
      <Facts
        items={[
          { label: 'Nouveau total', value: <Money cents={preview.totalCents} strong /> },
          { label: 'Déjà payé', value: <Money cents={preview.paidCents} /> },
          { label: 'Nouveau solde', value: <Money cents={preview.balanceCents} strong /> },
          { label: sources.length > 1 ? 'Séjours archivés' : 'Séjour archivé', value: sources.map((source) => `#${source.id} (${source.name ?? 'sans nom'})`).join(', ') },
        ]}
      />
    </>
  )
}
