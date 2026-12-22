// Comptabilité › Opérations diverses › Nouvelle (Michael, 2026-12-22) : une
// écriture tapée à la main, ligne par ligne, équilibrée avant de partir.
// Rendu par `Finance::ManualEntriesController#new` ; les règles (exercice
// ouvert, comptes de trésorerie refusés, équilibre) vivent dans
// `Accounting::PostManualEntry`, qui répond champ par champ.
import { Head, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  Button,
  Card,
  Code,
  Confirm,
  DateField,
  FileField,
  FormActions,
  FormErrors,
  FormSection,
  IconButton,
  Money,
  MoneyField,
  Notice,
  PageHeader,
  SearchableSelect,
  Status,
  Table,
  TextArea,
  TextField,
  UnsavedGuard,
  type Column,
  type SelectOption,
} from '../../../components/ui'
import { centsToInput, formatCents, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../../utils/money'
import { balanceOf, longDate, type FormLine } from './balance'

type DefaultLine = {
  accountId: string
  debitCents: number | null
  creditCents: number | null
  thirdPartyId: string
  teamId: string
  label: string
}

export type Props = {
  guide: GuideProps
  options: { entities: SelectOption[]; accounts: SelectOption[]; thirdParties: SelectOption[]; teams: SelectOption[] }
  closedMonths: string[]
  defaults: { legalEntityId: string | null; entryDate: string; label: string; reason: string; lines: DefaultLine[] }
  prefilled: boolean
  regularisationsUrl: string | null
  createUrl: string
  indexUrl: string
}

const toFormLine = (line: DefaultLine): FormLine => ({
  accountId: line.accountId ?? '',
  debit: centsToInput(line.debitCents),
  credit: centsToInput(line.creditCents),
  thirdPartyId: line.thirdPartyId ?? '',
  teamId: line.teamId ?? '',
  label: line.label ?? '',
})

const EMPTY_LINE: FormLine = { accountId: '', debit: '', credit: '', thirdPartyId: '', teamId: '', label: '' }

const LABELS: Record<string, string> = {
  legalEntityId: 'Structure',
  entryDate: 'Date',
  label: 'Libellé',
  reason: 'Motif',
  lines: 'Lignes',
  base: 'Opération',
  accountId: 'Compte',
  amount: 'Montant',
  thirdPartyId: 'Tiers',
  teamId: 'Pôle',
}

export default function New({ guide, options, closedMonths, defaults, prefilled, regularisationsUrl, createUrl, indexUrl }: Props) {
  const form = useForm({
    legalEntityId: defaults.legalEntityId ?? '',
    entryDate: defaults.entryDate,
    label: defaults.label,
    reason: defaults.reason,
    piece: null as File | null,
    lines: defaults.lines.map(toFormLine),
  })
  const [confirming, setConfirming] = useState(false)

  const errors = form.errors as Record<string, string | undefined>
  const error = (key: string) => errors[`manualEntry.${key}`]
  const clear = (key: string) => form.clearErrors(`manualEntry.${key}` as never)

  const balance = balanceOf(form.data.lines)
  const accountLabel = (id: string) => options.accounts.find((o) => String(o.value) === id)?.label ?? '—'
  const closedMonth = closedMonths.includes(form.data.entryDate.slice(0, 7))

  const setLine = (index: number, patch: Partial<FormLine>) => {
    form.setData(
      'lines',
      form.data.lines.map((line, i) => (i === index ? { ...line, ...patch } : line)),
    )
  }
  const removeLine = (index: number) => form.setData('lines', form.data.lines.filter((_, i) => i !== index))

  const ask = (event: FormEvent) => {
    event.preventDefault()
    let refused = false
    form.data.lines.forEach((line, index) => {
      if (isUnreadable(line.debit) || isUnreadable(line.credit)) {
        form.setError(`manualEntry.lines.${index}.amount` as never, UNREADABLE_AMOUNT as never)
        refused = true
      }
    })
    if (!refused) setConfirming(true)
  }

  const submit = () => {
    form.transform((data) => ({
      manual_entry: {
        legal_entity_id: data.legalEntityId,
        entry_date: data.entryDate,
        label: data.label,
        reason: data.reason,
        ...(data.piece ? { piece: data.piece } : {}),
        lines: data.lines.map((line) => ({
          account_id: line.accountId,
          debit_cents: toCents(line.debit),
          credit_cents: toCents(line.credit),
          third_party_id: line.thirdPartyId,
          team_id: line.teamId,
          label: line.label,
        })),
      },
    }))
    form.post(createUrl, { preserveScroll: true, onFinish: () => setConfirming(false) })
  }

  const kept = form.data.lines.filter((line) => line.accountId || toCents(line.debit) || toCents(line.credit))
  const summary: Column<FormLine>[] = [
    { key: 'account', label: 'Compte', render: (line) => accountLabel(line.accountId), mobile: 'title' },
    { key: 'debit', label: 'Débit', align: 'right', render: (line) => (toCents(line.debit) ? <Money cents={toCents(line.debit) ?? 0} /> : '') },
    { key: 'credit', label: 'Crédit', align: 'right', render: (line) => (toCents(line.credit) ? <Money cents={toCents(line.credit) ?? 0} /> : '') },
  ]

  return (
    <>
      <Head title="Nouvelle opération diverse" />
      <PageHeader
        over="Comptabilité · Opérations diverses"
        title="Nouvelle opération diverse"
        crumbs={[{ label: 'Opérations diverses', href: indexUrl }, { label: 'Nouvelle' }]}
        phrase="Une écriture tapée à la main : autant au débit qu’au crédit, un motif, et la pièce quand il y en a une."
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {prefilled && (
          <Notice tone="todo" title="Régularisations de l’à-nouveau, en miroir">
            Les comptes 490 à 493 repris dans l’à-nouveau sont posés à l’envers. Ajoute leur contrepartie (le produit ou la charge d’origine) avant de
            passer l’opération : l’à-nouveau ne la connaît pas.
          </Notice>
        )}
        {!prefilled && regularisationsUrl && (
          <Notice
            title="Des régularisations attendent leur extourne ?"
            action={
              <Button small href={regularisationsUrl}>
                Préremplir l’extourne
              </Button>
            }
          >
            L’à-nouveau de l’exercice porte des comptes de régularisation (490 à 493). Claudy peut poser leurs lignes en miroir au premier jour de
            l’exercice.
          </Notice>
        )}
        <UnsavedGuard dirty={form.isDirty && !form.processing} />
        <form className="ui-form" onSubmit={ask} noValidate>
          <FormErrors errors={errors} labels={LABELS} />
          <FormSection title="L’opération" hint="La structure, la date qui décide de l’exercice, et ce qu’elle fait.">
            <div className="ui-form-row">
              <SearchableSelect
                label="Structure"
                options={options.entities}
                value={form.data.legalEntityId}
                error={error('legalEntityId')}
                onChange={(value) => {
                  form.setData('legalEntityId', value)
                  clear('legalEntityId')
                }}
              />
              <DateField
                label="Date"
                value={form.data.entryDate}
                error={error('entryDate')}
                hint={closedMonth ? 'Ce mois est déjà arrêté : l’opération en changera les chiffres.' : undefined}
                onChange={(event) => {
                  form.setData('entryDate', event.target.value)
                  clear('entryDate')
                }}
              />
            </div>
            <TextField
              label="Libellé"
              value={form.data.label}
              error={error('label')}
              hint="Ce qu’on lira au grand livre (« Produits acquis 2026 : subside de la Région »)."
              onChange={(event) => {
                form.setData('label', event.target.value)
                clear('label')
              }}
            />
            <TextArea
              label="Motif"
              rows={2}
              value={form.data.reason}
              error={error('reason')}
              hint="Pourquoi cette opération, pour la relire dans six mois (« demandé par Gaëlle, mail du 5 janvier »)."
              onChange={(event) => {
                form.setData('reason', event.target.value)
                clear('reason')
              }}
            />
            <FileField
              label="Pièce (facultatif)"
              accept="application/pdf,image/*"
              hint={form.data.piece ? `${form.data.piece.name} choisi.` : 'Un PDF ou une photo : le calcul, le mail du comptable.'}
              onFiles={(files) => form.setData('piece', files[0] ?? null)}
            />
          </FormSection>

          <FormSection title="Les lignes" hint="Une ligne par compte. Chaque ligne a un montant au débit OU au crédit ; le tiers et le pôle sont facultatifs.">
            {error('lines') && <p className="ui-error">{error('lines')}</p>}
            {form.data.lines.map((line, index) => (
              <Card key={index} title={`Ligne ${index + 1}`} badge={form.data.lines.length > 2 ? <IconButton icon="trash" label={`Retirer la ligne ${index + 1}`} small onClick={() => removeLine(index)} /> : undefined}>
                <div className="ui-form">
                  <div className="ui-form-row">
                    <SearchableSelect
                      label="Compte"
                      options={options.accounts}
                      value={line.accountId}
                      error={error(`lines.${index}.accountId`)}
                      onChange={(value) => {
                        setLine(index, { accountId: value })
                        clear(`lines.${index}.accountId`)
                      }}
                    />
                    <MoneyField
                      label="Débit"
                      value={line.debit}
                      error={error(`lines.${index}.amount`)}
                      onChange={(event) => {
                        setLine(index, { debit: event.target.value, ...(event.target.value ? { credit: '' } : {}) })
                        clear(`lines.${index}.amount`)
                      }}
                    />
                    <MoneyField
                      label="Crédit"
                      value={line.credit}
                      onChange={(event) => {
                        setLine(index, { credit: event.target.value, ...(event.target.value ? { debit: '' } : {}) })
                        clear(`lines.${index}.amount`)
                      }}
                    />
                  </div>
                  <div className="ui-form-row">
                    <SearchableSelect
                      label="Tiers"
                      options={options.thirdParties}
                      value={line.thirdPartyId}
                      clearable
                      error={error(`lines.${index}.thirdPartyId`)}
                      onChange={(value) => setLine(index, { thirdPartyId: value })}
                    />
                    <SearchableSelect
                      label="Pôle"
                      options={options.teams}
                      value={line.teamId}
                      clearable
                      error={error(`lines.${index}.teamId`)}
                      onChange={(value) => setLine(index, { teamId: value })}
                    />
                    <TextField label="Libellé de la ligne" value={line.label} hint="Sinon, celui de l’opération." onChange={(event) => setLine(index, { label: event.target.value })} />
                  </div>
                </div>
              </Card>
            ))}
            <div>
              <Button small icon="plus" onClick={() => form.setData('lines', [...form.data.lines, { ...EMPTY_LINE }])}>
                Ajouter une ligne
              </Button>
            </div>
            <div className="ui-body" aria-live="polite">
              Débit <Money cents={balance.debitCents} strong /> · Crédit <Money cents={balance.creditCents} strong /> ·{' '}
              {balance.balanced ? (
                <Status kind="ok" label="Équilibrée" />
              ) : (
                <Status kind="todo" label={`Écart de ${formatCents(Math.abs(balance.debitCents - balance.creditCents))}`} />
              )}
            </div>
          </FormSection>

          <FormActions>
            <Button type="submit" variant="primary" disabled={!balance.balanced}>
              Vérifier et passer
            </Button>
            <Button variant="ghost" href={indexUrl}>
              Annuler
            </Button>
          </FormActions>
        </form>
      </div>

      <Confirm
        open={confirming}
        title="Passer cette opération au grand livre ?"
        confirmLabel="Passer au grand livre"
        cancelLabel="Revenir au formulaire"
        busy={form.processing}
        onConfirm={submit}
        onCancel={() => setConfirming(false)}
      >
        <p className="ui-body">
          {form.data.label || 'Sans libellé'} · le {longDate(form.data.entryDate)}
        </p>
        <Table columns={summary} rows={kept} rowKey={(line) => kept.indexOf(line)} caption="Lignes de l’opération" />
        {closedMonth && <Notice tone="todo">Ce mois est déjà arrêté : ses chiffres vont changer.</Notice>}
        <p className="ui-small ui-muted">
          Elle prend son numéro au journal <Code>Opérations diverses</Code> et ne se modifie plus : pour la corriger, on la contre-passe.
        </p>
      </Confirm>
    </>
  )
}
