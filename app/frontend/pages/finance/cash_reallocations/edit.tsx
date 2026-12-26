// MODIFIER LA VENTILATION d'une ligne déjà affectée, même comptabilisée : toutes
// ses parts sur un écran, enregistrées ensemble ou pas du tout. Rendu par
// `Finance::CashReallocationsController#edit`.
import { Head, router, usePage } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PartFields, PartsBalance } from '../../../components/finance/queue/PartFields'
import { anyUnreadable, balance, newPart, partParams, restFor, type Part, type PartChoices } from '../../../components/finance/queue/parts'
import { Button, Card, FormActions, FormErrors, Notice, PageHeader, UnsavedGuard } from '../../../components/ui'
import { centsToInput, formatCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'

export type Props = {
  guide: GuideProps
  entry: { label: string; sub: string; communication: string | null; amountCents: number; reference: string | null; entityId: string }
  parts: { id: number; accountId: string; teamId: string; entityId: string; amountCents: number; document: string | null }[]
  choices: PartChoices
  urls: { save: string; entry: string }
}

export default function Edit({ guide, entry, parts: saved, choices, urls }: Props) {
  const errors = usePage().props.errors as Record<string, string | undefined>
  const [parts, setParts] = useState<Part[]>(() => saved.map(({ amountCents, ...part }) => ({ ...part, key: String(part.id), amount: centsToInput(amountCents) })))
  const [changed, setChanged] = useState(false)
  const [sending, setSending] = useState(false)
  const blocked = parts.length > 0 && balance(parts, entry.amountCents).exceeds

  const update = (change: (all: Part[]) => Part[]) => {
    setChanged(true)
    setParts(change)
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (sending || blocked || anyUnreadable(parts)) return
    // Un objet numéroté, dans l'ordre de l'écran.
    router.patch(
      urls.save,
      { parts: Object.fromEntries(parts.map((part, index) => [String(index), partParams(part)])) },
      { ...keep, onStart: () => setSending(true), onFinish: () => setSending(false) },
    )
  }

  return (
    <>
      <Head title="Modifier la ventilation" />
      <PageHeader
        dense
        title="Modifier la ventilation"
        phrase={`${entry.label}, ${formatCents(entry.amountCents)}`}
        actions={
          <Button variant="ghost" href={urls.entry}>
            Retour à la ligne
          </Button>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <p className="ui-body">
          {entry.sub}
          {entry.communication && <span className="ui-xp-sub">{entry.communication}</span>}
        </p>
        {entry.reference && (
          <Notice tone="todo" title={`Cette ligne est comptabilisée (${entry.reference})`}>
            En enregistrant, son écriture sera contre-passée, pas effacée, puis la ligne se recomptabilisera avec la nouvelle ventilation si elle couvre tout le
            montant.
          </Notice>
        )}
        <UnsavedGuard dirty={changed && !sending} />
        <Card title="Les parts de la ligne" sub={`Leur total ne peut pas dépasser ${formatCents(entry.amountCents)}. Tout s’enregistre ensemble, ou rien.`}>
          <form className="ui-bk-alloc" onSubmit={submit}>
            <FormErrors errors={errors} labels={{ base: 'La ventilation' }} />
            {parts.map((part) => (
              <PartFields
                key={part.key}
                part={part}
                choices={choices}
                onChange={(patch) => update((all) => all.map((other) => (other.key === part.key ? { ...other, ...patch } : other)))}
                onRemove={() => update((all) => all.filter(({ key }) => key !== part.key))}
              />
            ))}
            <div className="ui-bk-inline">
              <Button small variant="ghost" icon="plus" onClick={() => update((all) => [...all, newPart(entry.entityId, restFor(all, entry.amountCents))])}>
                Ajouter une part
              </Button>
              <PartsBalance parts={parts} total={entry.amountCents} />
            </div>
            <FormActions>
              <Button type="submit" variant="primary" loading={sending} disabled={blocked}>
                Enregistrer la ventilation
              </Button>
              <Button variant="ghost" href={urls.entry}>
                Annuler
              </Button>
            </FormActions>
          </form>
        </Card>
      </div>
    </>
  )
}
