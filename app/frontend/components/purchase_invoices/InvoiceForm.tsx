// LE FORMULAIRE d'une facture d'achat ou d'une note de crédit : la saisie à
// gauche, la pièce à droite. Le reste à ventiler se calcule pendant qu'on tape :
// sur une facture à vingt lignes, découvrir le déséquilibre à la fin voudrait
// dire tout relire.
import { Link, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { centsToInput, formatCents, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import {
  Button,
  Card,
  CheckboxField,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  Notice,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'
import { allocate, blankLine, convert, isEmpty, vatOf, type InvoiceLine } from './allocation'
import { Piece, type PieceDocument } from './Piece'
import { SupplierDialog, type SupplierDraft } from './SupplierDialog'

export type InvoiceFormProps = {
  invoice: {
    id: number | null
    title: string
    kind: string
    creditedInvoiceId: string
    thirdPartyId: string
    legalEntityId: string
    number: string
    totalCents: number | null
    issuedOn: string
    dueOn: string
    paymentReference: string
    amountsIncludeVat: boolean
    lines: { id: number | null; accountId: string; teamId: string; label: string; amountCents: number | null; vatRate: string }[]
    settledVia: string
    settledOn: string
    requiresValidation: boolean
    validationTeamId: string
    notes: string
    document: PieceDocument | null
  }
  choices: Record<'kinds' | 'suppliers' | 'entities' | 'teams' | 'accounts' | 'humans' | 'vatRates' | 'creditable', SelectOption[]>
  quickSupplierUrl: string
  supplierDraft?: SupplierDraft | null
  // La facture qui a déjà cette pièce ou ce numéro, après un envoi refusé.
  existing: { label: string; url: string } | null
  url: string
  cancelUrl: string
}

// Déjà réglée ? On le DIT sans cocher « Payée » : le paiement reste un
// rapprochement, mais la facture ne part pas se faire payer une seconde fois.
const SETTLEMENTS = [
  { value: '', label: 'À payer', hint: 'Elle rejoindra la file « À payer » une fois comptabilisée.' },
  { value: 'direct_debit', label: 'Domiciliation', hint: 'La banque la prélèvera : pas de virement à faire, elle reste attendue en trésorerie.' },
  { value: 'bank', label: 'Déjà réglée par la banque', hint: 'Carte ou virement déjà fait : la ligne du relevé la soldera.' },
  { value: 'cash', label: 'Payée en espèces', hint: 'La sortie de caisse se crée quand elle est comptabilisée.' },
  { value: 'offset', label: 'Réglée par compensation', hint: 'Éteinte avec d’autres dettes, sans argent : hors « À payer » et trésorerie.' },
  { value: 'member', label: 'Payée par un membre', hint: 'Elle va sur sa note de frais, qui la rembourse et porte la charge.' },
]

const LABELS: Record<string, string> = {
  thirdParty: 'Fournisseur',
  legalEntity: 'Structure',
  number: 'Numéro de la pièce',
  totalCents: 'Montant total',
  issuedOn: 'Date de la pièce',
  paymentReference: 'Communication du paiement',
  creditedInvoice: 'Facture corrigée',
  document: 'Pièce justificative',
  base: 'La facture',
  account: 'Compte',
  amount: 'Montant de la ligne',
}

export function InvoiceForm({ invoice, choices, quickSupplierUrl, supplierDraft = null, existing, url, cancelUrl }: InvoiceFormProps) {
  const { id, title, totalCents, lines: saved, document, ...fields } = invoice
  const form = useForm({
    ...fields,
    total: centsToInput(totalCents),
    lines: saved.length
      ? saved.map(({ amountCents, ...line }, index): InvoiceLine => ({ ...line, key: `ligne-${line.id ?? `lue-${index}`}`, amount: centsToInput(amountCents) }))
      : [blankLine()],
    settledByHumanId: '',
    file: null as File | null,
  })
  // Les lignes enregistrées qu'on retire : Rails les supprime à l'enregistrement.
  const [removed, setRemoved] = useState<number[]>([])
  const [suppliers, setSuppliers] = useState(choices.suppliers)
  const [creating, setCreating] = useState(false)

  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const creditNote = data.kind === 'credit_note'
  const included = data.amountsIncludeVat
  // Un champ corrigé perd son erreur ; Rails nomme le total et les liens autrement que le formulaire.
  const set = (patch: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...patch }))
    form.clearErrors(...(Object.keys(patch).flatMap((field) => [field, field.replace(/Id$/, ''), ...(field === 'total' ? ['totalCents'] : [])]) as never[]))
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

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const problems = check(data)
    if (Object.keys(problems).length > 0) {
      form.clearErrors()
      form.setError(problems as never)
      return
    }
    // Une note de crédit ne se paie pas, elle se rembourse.
    const settledVia = creditNote ? '' : data.settledVia
    form.transform((all) => ({
      purchase_invoice: {
        kind: all.kind,
        credited_invoice_id: creditNote ? all.creditedInvoiceId : '',
        third_party_id: all.thirdPartyId,
        legal_entity_id: all.legalEntityId,
        number: all.number,
        total_euros: centsToInput(toCents(all.total)),
        issued_on: all.issuedOn,
        due_on: all.dueOn,
        payment_reference: all.paymentReference,
        amounts_include_vat: all.amountsIncludeVat ? '1' : '0',
        // Numérotées, pas en tableau : avec un fichier, Rails mélangerait les
        // lignes. Les retirées à la fin.
        purchase_invoice_lines_attributes: Object.fromEntries(
          [...all.lines.filter((line) => !isEmpty(line)).map(toAttributes), ...removed.map((line) => ({ id: line, _destroy: '1' }))].map((line, index) => [index, line]),
        ),
        settled_via: settledVia,
        settled_on: DATED.includes(settledVia) ? all.settledOn : '',
        settled_by_human_id: settledVia === 'member' ? all.settledByHumanId : '',
        requires_validation: all.requiresValidation ? '1' : '0',
        validation_team_id: all.validationTeamId,
        notes: all.notes,
        ...(all.file ? { document: all.file } : {}),
      },
    }))
    if (id === null) form.post(url, { preserveScroll: true })
    else form.patch(url, { preserveScroll: true })
  }

  const settlement = SETTLEMENTS.find((option) => option.value === data.settledVia)
  return (
    <>
      <UnsavedGuard dirty={(form.isDirty || removed.length > 0) && !form.processing} />
      <SupplierDialog
        open={creating}
        onClose={() => setCreating(false)}
        url={quickSupplierUrl}
        draft={supplierDraft}
        onCreated={(supplier) => {
          setSuppliers((before) => [...before.filter((other) => other.value !== supplier.value), supplier].sort((a, b) => a.label.localeCompare(b.label, 'fr')))
          set({ thirdPartyId: String(supplier.value) })
          form.clearErrors('thirdParty' as never)
          setCreating(false)
        }}
      />
      <form className="ui-bk-encode" onSubmit={submit} noValidate aria-label={title}>
        <div className="ui-form">
          <FormErrors errors={errors} labels={LABELS} />
          {existing && Object.keys(errors).length > 0 && (
            <Notice tone="todo">
              Déjà encodée ? Regarde <a href={existing.url}>{existing.label}</a>.
            </Notice>
          )}
          <FormSection title="La pièce" hint="Relis chaque champ contre le document. Les montants se tapent toujours positifs, même pour une note de crédit.">
            <ChoiceField label="Type" options={choices.kinds} value={data.kind} onChange={(kind) => set({ kind })} />
            {creditNote && (
              <SearchableSelect
                label={LABELS.creditedInvoice}
                clearable
                options={choices.creditable}
                value={data.creditedInvoiceId}
                placeholder="Aucune : le fournisseur nous rembourse"
                error={errors.creditedInvoice ?? errors.creditedInvoiceId}
                hint="La note s’impute sur ce qui reste à payer de cette facture. Sans facture, ou si elle est déjà payée, le remboursement se rapproche depuis « À affecter »."
                onChange={(creditedInvoiceId) => set({ creditedInvoiceId })}
              />
            )}
            <div className="ui-bk-inline">
              <SearchableSelect
                label={LABELS.thirdParty}
                options={suppliers}
                value={data.thirdPartyId}
                placeholder="Chercher un fournisseur…"
                error={errors.thirdParty}
                onChange={(thirdPartyId) => {
                  set({ thirdPartyId })
                  form.clearErrors('thirdParty' as never)
                }}
              />
              <Button icon="plus" onClick={() => setCreating(true)}>
                Nouveau fournisseur
              </Button>
            </div>
            <ChoiceField label={LABELS.legalEntity} options={choices.entities} value={data.legalEntityId} error={errors.legalEntity} onChange={(legalEntityId) => set({ legalEntityId })} />
            <div className="ui-form-row">
              <TextField label={LABELS.number} value={data.number} error={errors.number} autoComplete="off" onChange={(event) => set({ number: event.target.value })} />
              <MoneyField label="Montant total, TVA comprise" required value={data.total} error={errors.totalCents} placeholder="0,00" onChange={(event) => set({ total: event.target.value })} />
            </div>
            <div className="ui-form-row">
              <DateField label={LABELS.issuedOn} required value={data.issuedOn} error={errors.issuedOn} onChange={(event) => set({ issuedOn: event.target.value })} />
              <DateField label="Échéance" value={data.dueOn} error={errors.dueOn} onChange={(event) => set({ dueOn: event.target.value })} />
            </div>
            <TextField
              label={LABELS.paymentReference}
              value={data.paymentReference}
              error={errors.paymentReference}
              placeholder="+++000/0000/00097+++"
              hint="Vide, « À payer » propose le numéro de la facture."
              autoComplete="off"
              onChange={(event) => set({ paymentReference: event.target.value })}
            />
          </FormSection>

          <FormSection title="La ventilation" hint="Une ligne par compte de charge, jusqu’à couvrir le total. Tu peux enregistrer maintenant et la compléter plus tard.">
            <ChoiceField
              label="Montants tapés"
              options={[
                { value: 'non', label: 'HTVA' },
                { value: 'oui', label: 'TVA comprise' },
              ]}
              value={included ? 'oui' : 'non'}
              hint="Comme sur la pièce : HTVA pour une facture, TVA comprise pour un ticket de caisse."
              onChange={(mode) => {
                const next = mode === 'oui'
                if (next !== included) set({ amountsIncludeVat: next, lines: data.lines.map((line) => convert(line, next)) })
              }}
            />
            {data.lines.map((line, index) => (
              <LineCard
                key={line.key}
                line={line}
                title={`Ligne ${index + 1}`}
                included={included}
                choices={choices}
                error={(field) => errors[`lines.${index}.${field}`]}
                onChange={(patch) => change(index, patch)}
                onRemove={() => remove(index)}
              />
            ))}
            <div className="ui-form-act">
              <Button icon="plus" onClick={() => set({ lines: [...data.lines, blankLine()] })}>
                Ajouter une ligne
              </Button>
            </div>
            <Totals lines={data.lines} included={included} total={data.total} />
          </FormSection>

          {!creditNote && (
            <FormSection title="Le règlement" hint="Si l’argent est déjà parti, dis-le ici : elle ne sera pas payée deux fois.">
              <ChoiceField label="Comment elle se paie" options={SETTLEMENTS} value={data.settledVia} hint={settlement?.hint} onChange={(settledVia) => set({ settledVia })} />
              {DATED.includes(data.settledVia) && (
                <DateField
                  label="Réglée ou prélevée le"
                  value={data.settledOn}
                  hint="Sans date : l’échéance pour une domiciliation, sinon la date de la pièce."
                  onChange={(event) => set({ settledOn: event.target.value })}
                />
              )}
              {data.settledVia === 'member' && (
                <SearchableSelect
                  label="Le membre qui a payé"
                  clearable
                  options={choices.humans}
                  value={data.settledByHumanId}
                  placeholder="Chercher un membre…"
                  hint="La dépense s’ajoute à sa note de frais encore enregistrée, ou à une nouvelle note."
                  onChange={(settledByHumanId) => set({ settledByHumanId })}
                />
              )}
            </FormSection>
          )}

          <FormSection title="Validation et notes">
            <CheckboxField
              label="Un pôle doit dire oui avant qu’elle soit payable"
              checked={data.requiresValidation}
              onChange={(event) => set({ requiresValidation: event.target.checked })}
            />
            {data.requiresValidation && (
              <SearchableSelect
                label="Pôle concerné"
                clearable
                options={choices.teams}
                value={data.validationTeamId}
                placeholder="Aucun pôle"
                onChange={(validationTeamId) => set({ validationTeamId })}
              />
            )}
            <TextArea label="Notes" rows={3} value={data.notes} onChange={(event) => set({ notes: event.target.value })} />
          </FormSection>

          <FormActions>
            <Button type="submit" variant="primary" loading={form.processing}>
              Enregistrer
            </Button>
            <Link className="ui-btn ui-btn-g" href={cancelUrl}>
              Annuler
            </Link>
          </FormActions>
        </div>
        <div className="ui-bk-piece">
          <Piece document={document} file={data.file} error={errors.document} onFile={(file) => set({ file })} />
        </div>
      </form>
    </>
  )
}

// Les règlements qui ont une date : l'argent a bougé, ou bougera ce jour-là.
const DATED = ['direct_debit', 'bank', 'cash', 'offset']

// Ce que Rails ne peut pas dire ligne par ligne.
function check({ thirdPartyId, total, lines }: { thirdPartyId: string; total: string; lines: InvoiceLine[] }): Record<string, string> {
  const problems: Record<string, string> = {}
  if (!thirdPartyId) problems.thirdParty = 'Choisis le fournisseur, ou crée-le.'
  if (isUnreadable(total)) problems.totalCents = UNREADABLE_AMOUNT
  else if (!toCents(total)) problems.totalCents = 'Tape le montant total de la pièce.'
  lines.forEach((line, index) => {
    if (isEmpty(line)) return
    if (!line.accountId) problems[`lines.${index}.account`] = 'Choisis le compte de charge de cette ligne.'
    if (isUnreadable(line.amount)) problems[`lines.${index}.amount`] = UNREADABLE_AMOUNT
    else if (!toCents(line.amount)) problems[`lines.${index}.amount`] = 'Tape le montant de cette ligne, ou retire-la.'
  })
  return problems
}

function toAttributes(line: InvoiceLine) {
  return {
    ...(line.id === null ? {} : { id: line.id }),
    general_account_id: line.accountId,
    team_id: line.teamId,
    label: line.label,
    entered_euros: centsToInput(toCents(line.amount)),
    vat_rate: line.vatRate,
  }
}

function LineCard({
  line,
  title,
  included,
  choices,
  error,
  onChange,
  onRemove,
}: {
  line: InvoiceLine
  title: string
  included: boolean
  choices: InvoiceFormProps['choices']
  error: (field: string) => string | undefined
  onChange: (patch: Partial<InvoiceLine>) => void
  onRemove: () => void
}) {
  return (
    <Card title={title}>
      <div className="ui-form">
        <SearchableSelect label="Compte" options={choices.accounts} value={line.accountId} placeholder="Chercher un compte…" error={error('account')} onChange={(accountId) => onChange({ accountId })} />
        <div className="ui-form-row">
          <SearchableSelect label="Pôle" clearable options={choices.teams} value={line.teamId} placeholder="Aucun pôle" onChange={(teamId) => onChange({ teamId })} />
          <TextField label="Libellé" value={line.label} onChange={(event) => onChange({ label: event.target.value })} />
        </div>
        <div className="ui-form-row">
          <MoneyField
            label={included ? 'Montant TVA comprise' : 'Montant HTVA'}
            value={line.amount}
            placeholder="0,00"
            error={error('amount')}
            hint={counterpart(line, included)}
            onChange={(event) => onChange({ amount: event.target.value })}
          />
          <ChoiceField label="TVA" options={choices.vatRates} value={line.vatRate} onChange={(vatRate) => onChange({ vatRate })} />
        </div>
        <div className="ui-form-act">
          <Button small variant="ghost" icon="trash" onClick={onRemove} aria-label={`Retirer : ${title}`}>
            Retirer
          </Button>
        </div>
      </div>
    </Card>
  )
}

// Ce que le montant tapé donne de l'autre côté (« 120,55 € HTVA + 7,23 € de
// TVA ») : on vérifie la ligne contre la pièce sans calculer.
function counterpart(line: InvoiceLine, included: boolean): string | undefined {
  const cents = toCents(line.amount)
  const rate = Number(line.vatRate)
  if (!cents || rate === 0) return undefined
  const vat = vatOf(cents, rate, included)
  return included ? `${formatCents(cents - vat)} HTVA + ${formatCents(vat)} de TVA` : `${formatCents(cents + vat)} TVA comprise`
}

function Totals({ lines, included, total }: { lines: InvoiceLine[]; included: boolean; total: string }) {
  const totalCents = toCents(total) ?? 0
  const { netCents, vatCents, remainingCents } = allocate(lines, included, totalCents)
  const done = remainingCents === 0 && totalCents !== 0
  return (
    <div>
      <ul className="ui-bk-sum">
        <li>
          <span>Ventilé HTVA</span>
          <span>{formatCents(netCents)}</span>
        </li>
        <li>
          <span>TVA</span>
          <span>{formatCents(vatCents)}</span>
        </li>
        <li>
          <span>Reste à ventiler</span>
          <span>{formatCents(remainingCents)}</span>
        </li>
      </ul>
      {totalCents !== 0 && (
        <p className={`ui-bk-rest${done ? ' is-done' : remainingCents < 0 ? ' is-over' : ''}`} role="status">
          {done ? 'La ventilation couvre la facture.' : remainingCents > 0 ? 'Il reste à ventiler avant de pouvoir envoyer au paiement.' : 'La ventilation dépasse le total de la facture.'}
        </p>
      )}
    </div>
  )
}
