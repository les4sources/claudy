import { Link, router, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { formatCents } from '../../utils/money'
import { Amount } from './Amount'
import { Button, Card, ChoiceField, DateField, FormActions, FormErrors, Notice, Stat, Stats, TextArea, TextField, UnsavedGuard } from '../ui'

type Denomination = { key: string; cents: number; label: string }

export type CashCountFormProps = {
  account: string | null
  count: { countedOn: string; comment: string; resolution: string; quantities: { key: string; quantity: string }[] }
  notes: Denomination[]
  coins: Denomination[]
  expectedCents: number
  expectedDetail: string | null
  urls: { index: string; save: string }
}

// Deux issues, jamais une troisième : on part chercher l'origine (rien n'est
// écrit) ou on assume l'écart. Lisser en silence n'est pas une option.
const RESOLUTIONS = [
  {
    value: 'investigate',
    label: 'Je retrouve l’origine',
    hint: 'Le comptage reste en brouillon, rien n’est écrit en comptabilité, et on repart sur la feuille du mois pour saisir la ligne qui manque.',
  },
  {
    value: 'unexplained',
    label: 'Écart inexpliqué',
    hint: 'Le comptage est validé et une ligne d’ajustement est écrite sur le compte des écarts de caisse, à la date du comptage.',
  },
]

const verdict = (difference: number) => {
  if (difference === 0) return 'La caisse tombe juste.'
  return difference > 0 ? 'Il y a plus dans le tiroir que ce que la comptabilité attend.' : 'Il manque de l’argent dans le tiroir.'
}

// La grille de comptage (epic #243) : billets puis pièces, dans l'ordre où on
// vide un tiroir. Le total et l'écart suivent la frappe : découvrir l'écart sur
// l'écran d'après est ce qui fait qu'on ne recompte pas. Le serveur refait le
// calcul de son côté.
export function CashCountForm({ account, count, notes, coins, expectedCents, expectedDetail, urls }: CashCountFormProps) {
  const form = useForm({
    countedOn: count.countedOn,
    comment: count.comment,
    resolution: count.resolution,
    // Vide, pas zéro : « 0 » et « pas encore compté » ne disent pas la même chose.
    quantities: Object.fromEntries(count.quantities.map(({ key, quantity }) => [key, quantity])) as Record<string, string>,
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const counted = [...notes, ...coins].reduce((total, { key, cents }) => total + cents * (parseInt(data.quantities[key] ?? '', 10) || 0), 0)
  const difference = counted - expectedCents

  // Le solde théorique est celui de la date comptée : il se relit avec elle.
  const readExpected = () => {
    if (data.countedOn) router.reload({ only: ['expectedCents', 'expectedDetail'], data: { counted_on: data.countedOn }, preserveUrl: true })
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      cash_count: { counted_on: all.countedOn, denominations: all.quantities, comment: all.comment, resolution: all.resolution },
    }))
    if (urls.save === urls.index) form.post(urls.save, { preserveScroll: true })
    else form.patch(urls.save, { preserveScroll: true })
  }

  const grid = (title: string, units: Denomination[]) => (
    <Card title={title}>
      <div className="ui-bk-grid">
        {units.map(({ key, label }) => (
          <TextField
            key={key}
            label={label}
            type="number"
            min={0}
            step={1}
            inputMode="numeric"
            placeholder="0"
            value={data.quantities[key] ?? ''}
            onChange={(event) => form.setData('quantities', { ...data.quantities, [key]: event.target.value })}
          />
        ))}
      </div>
    </Card>
  )

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-stack" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={{ base: 'Le comptage', comment: 'Commentaire', countedOn: 'Compté le' }} />
        <div className="ui-form-row">
          <DateField
            label="Compté le"
            value={data.countedOn}
            error={errors.countedOn}
            hint={account ?? undefined}
            onChange={(event) => form.setData('countedOn', event.target.value)}
            onBlur={readExpected}
          />
        </div>
        <div className="ui-bk-halves">
          {grid('Billets', notes)}
          {grid('Pièces', coins)}
        </div>
        <Stats label="Le comptage">
          <Stat label="Compté" value={formatCents(counted)} />
          <Stat label="Solde théorique" value={<Amount cents={expectedCents} detail={expectedDetail} />} />
          <Stat label="Écart" value={`${difference > 0 ? '+' : ''}${formatCents(difference)}`} sub={verdict(difference)} />
        </Stats>
        {difference !== 0 && (
          <Notice tone="todo" title="La caisse ne tombe pas juste">
            <div className="ui-form">
              <p>Écris ce que tu sais (même « je ne sais pas » est une information quand c’est daté), puis choisis quoi en faire.</p>
              <TextArea label="Commentaire" rows={2} value={data.comment} error={errors.comment} onChange={(event) => form.setData('comment', event.target.value)} />
              <ChoiceField
                label="Que faire de cet écart ?"
                options={RESOLUTIONS}
                value={data.resolution}
                hint={RESOLUTIONS.find((choice) => choice.value === data.resolution)?.hint}
                onChange={(resolution) => form.setData('resolution', resolution)}
              />
            </div>
          </Notice>
        )}
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Valider le comptage
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
