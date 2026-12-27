// LE FORMULAIRE d'une facture de vente sans réservation : son client, ses
// lignes de produit, son PDF à côté. L'enregistrer passe l'écriture au journal
// Ventes ; les lignes doivent donc couvrir le total.
import { Link, router, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import { LineCard, toAttributes, Totals } from '../finance/InvoiceLines'
import { blankLine, isEmpty, type InvoiceLine } from '../purchase_invoices/allocation'
import { Piece, type PieceDocument } from '../purchase_invoices/Piece'
import {
  Button,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type SalesInvoiceFormProps = {
  invoice: {
    id: number | null
    title: string
    kind: string
    thirdPartyId: string
    creditedInvoiceId: string
    legalEntityId: string
    number: string
    totalCents: number | null
    issuedOn: string
    notes: string
    posted: boolean
    lines: { id: number | null; accountId: string; teamId: string; label: string; amountCents: number | null; vatRate: string }[]
    document: PieceDocument | null
  }
  choices: Record<'kinds' | 'thirdParties' | 'accounts' | 'teams' | 'vatRates' | 'creditable', SelectOption[]> & { entities: (SelectOption & { vatSubject: boolean })[] }
  newThirdPartyUrl: string
  url: string
  cancelUrl: string
}

export const LABELS: Record<string, string> = {
  thirdParty: 'Client',
  legalEntity: 'Structure qui facture',
  number: 'Numéro OkiOki',
  totalCents: 'Montant total',
  issuedOn: 'Date d’émission',
  creditedInvoice: 'Facture corrigée',
  document: 'PDF',
  base: 'La facture',
  account: 'Compte',
  amount: 'Montant de la ligne',
}

export function SalesInvoiceForm({ invoice, choices, newThirdPartyUrl, url, cancelUrl }: SalesInvoiceFormProps) {
  const { id, title, totalCents, posted: _posted, lines: saved, document, ...fields } = invoice
  const form = useForm({
    ...fields,
    total: centsToInput(totalCents),
    lines: saved.map(({ amountCents, ...line }, index): InvoiceLine => ({ ...line, key: `ligne-${line.id ?? `prete-${index}`}`, amount: centsToInput(amountCents) })),
    file: null as File | null,
  })
  const [removed, setRemoved] = useState<number[]>([])

  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const creditNote = data.kind === 'credit_note'
  const entityOf = (value: string) => choices.entities.find((entity) => String(entity.value) === value)
  const entity = entityOf(data.legalEntityId)
  const defaultRate = entity?.vatSubject ? '21' : '0'

  // Un champ corrigé perd son erreur ; Rails nomme le total et les liens autrement que le formulaire.
  const set = (patch: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...patch }))
    form.clearErrors(...([...Object.keys(patch).flatMap((field) => [field, field.replace(/Id$/, '')]), 'totalCents', 'base'] as never[]))
  }
  const change = (index: number, patch: Partial<InvoiceLine>) => {
    set({ lines: data.lines.map((line, i) => (i === index ? { ...line, ...patch } : line)) })
    form.clearErrors(...(Object.keys(patch).map((field) => `lines.${index}.${field === 'accountId' ? 'account' : field}`) as never[]))
  }
  const remove = (index: number) => {
    const line = data.lines[index]
    if (line.id !== null) setRemoved([...removed, line.id])
    set({ lines: data.lines.filter((_, i) => i !== index) })
    form.clearErrors()
  }
  // Une structure exemptée facture à 0 % : Rails refuserait un autre taux.
  const chooseEntity = (legalEntityId: string) => {
    const subject = entityOf(legalEntityId)?.vatSubject
    set({ legalEntityId, lines: data.lines.map((line) => (subject ? (isEmpty(line) ? { ...line, vatRate: '21' } : line) : { ...line, vatRate: '0' })) })
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const problems = check(data)
    if (Object.keys(problems).length > 0) {
      form.clearErrors()
      form.setError(problems as never)
      return
    }
    form.transform((all) => ({
      sales_invoice: {
        kind: all.kind,
        third_party_id: all.thirdPartyId,
        credited_invoice_id: creditNote ? all.creditedInvoiceId : '',
        legal_entity_id: all.legalEntityId,
        number: all.number,
        issued_on: all.issuedOn,
        total: centsToInput(toCents(all.total)),
        notes: all.notes,
        // Numérotées, pas en tableau : avec un fichier, Rails mélangerait les lignes.
        sales_invoice_lines_attributes: Object.fromEntries(
          [...all.lines.filter((line) => !isEmpty(line)).map(toAttributes), ...removed.map((line) => ({ id: line, _destroy: '1' }))].map((line, index) => [index, line]),
        ),
        ...(all.file ? { document: all.file } : {}),
      },
    }))
    if (id === null) form.post(url, { preserveScroll: true })
    else form.patch(url, { preserveScroll: true })
  }

  // Le nouveau tiers se crée dans un autre onglet : au retour, la liste se
  // recharge et la saisie reste.
  const awaitThirdParty = () => window.addEventListener('focus', () => router.reload({ only: ['choices'] }), { once: true })

  return (
    <>
      <UnsavedGuard dirty={(form.isDirty || removed.length > 0) && !form.processing} />
      <form className="ui-bk-encode" onSubmit={submit} noValidate aria-label={title}>
        <div className="ui-form">
          <FormErrors errors={errors} labels={LABELS} />
          <FormSection title="La facture" hint="Comme sur le PDF d’OkiOki. Les montants se tapent toujours positifs, même pour une note de crédit.">
            <ChoiceField label="Type" options={choices.kinds} value={data.kind} onChange={(kind) => set({ kind })} />
            {creditNote && (
              <SearchableSelect
                label={LABELS.creditedInvoice}
                clearable
                options={choices.creditable}
                value={data.creditedInvoiceId}
                placeholder="Aucune"
                error={errors.creditedInvoice}
                hint="La note réduit ce qui reste dû sur cette facture."
                onChange={(creditedInvoiceId) => set({ creditedInvoiceId })}
              />
            )}
            <div className="ui-bk-inline">
              <SearchableSelect
                label={LABELS.thirdParty}
                options={choices.thirdParties}
                value={data.thirdPartyId}
                placeholder="Chercher un tiers…"
                error={errors.thirdParty}
                onChange={(thirdPartyId) => set({ thirdPartyId })}
              />
              <Button icon="plus" href={newThirdPartyUrl} external onClick={awaitThirdParty}>
                Nouveau tiers
              </Button>
            </div>
            <ChoiceField
              label={LABELS.legalEntity}
              options={choices.entities}
              value={data.legalEntityId}
              error={errors.legalEntity}
              hint={entity && !entity.vatSubject ? `${entity.label} n’est pas assujettie : les lignes se facturent à 0 % et tout part au produit.` : undefined}
              onChange={chooseEntity}
            />
            <div className="ui-form-row">
              <TextField label={LABELS.number} required value={data.number} error={errors.number} placeholder="2026-047" autoComplete="off" onChange={(event) => set({ number: event.target.value })} />
              <MoneyField label="Montant total, TVA comprise" required value={data.total} error={errors.totalCents} placeholder="0,00" onChange={(event) => set({ total: event.target.value })} />
            </div>
            <DateField label={LABELS.issuedOn} required value={data.issuedOn} error={errors.issuedOn} onChange={(event) => set({ issuedOn: event.target.value })} />
          </FormSection>

          <FormSection title="Les lignes" hint="Une ligne par compte de produit, HTVA, jusqu’à couvrir le total.">
            {data.lines.map((line, index) => (
              <LineCard
                key={line.key}
                line={line}
                title={`Ligne ${index + 1}`}
                included={false}
                choices={choices}
                accountLabel="Compte de produit"
                error={(field) => errors[`lines.${index}.${field}`]}
                onChange={(patch) => change(index, patch)}
                onRemove={() => remove(index)}
              />
            ))}
            <div className="ui-form-act">
              <Button icon="plus" onClick={() => set({ lines: [...data.lines, blankLine(defaultRate)] })}>
                Ajouter une ligne
              </Button>
            </div>
            <Totals lines={data.lines} included={false} total={data.total} open="Les lignes doivent couvrir le total avant d’enregistrer." />
          </FormSection>

          <FormSection title="Notes">
            <TextArea label="Notes" rows={3} value={data.notes} onChange={(event) => set({ notes: event.target.value })} />
          </FormSection>

          <FormActions>
            <Button type="submit" variant="primary" loading={form.processing}>
              {id === null ? 'Enregistrer et comptabiliser' : 'Enregistrer'}
            </Button>
            <Link className="ui-btn ui-btn-g" href={cancelUrl}>
              Annuler
            </Link>
          </FormActions>
          <p className="ui-hint">L’écriture part au journal Ventes : débit du 400000 sur le tiers, crédit des comptes de produit, et du 451000 si la structure est assujettie.</p>
        </div>
        <div className="ui-bk-piece">
          <Piece document={document} file={data.file} error={errors.document} accept="application/pdf" label="Le PDF de la facture" onFile={(file) => set({ file })} />
        </div>
      </form>
    </>
  )
}

// Ce que Rails ne peut pas dire ligne par ligne.
function check({ thirdPartyId, number, total, lines }: { thirdPartyId: string; number: string; total: string; lines: InvoiceLine[] }): Record<string, string> {
  const problems: Record<string, string> = {}
  if (!thirdPartyId) problems.thirdParty = 'Choisis le client, ou crée-le.'
  if (!number.trim()) problems.number = 'Tape le numéro de la facture OkiOki.'
  if (isUnreadable(total)) problems.totalCents = UNREADABLE_AMOUNT
  else if (!toCents(total)) problems.totalCents = 'Tape le montant total de la facture.'
  lines.forEach((line, index) => {
    if (isEmpty(line)) return
    if (!line.accountId) problems[`lines.${index}.account`] = 'Choisis le compte de produit de cette ligne.'
    if (isUnreadable(line.amount)) problems[`lines.${index}.amount`] = UNREADABLE_AMOUNT
    else if (!toCents(line.amount)) problems[`lines.${index}.amount`] = 'Tape le montant de cette ligne, ou retire-la.'
  })
  return problems
}
