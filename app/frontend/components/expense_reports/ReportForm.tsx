// LE FORMULAIRE d'une note de frais ou de mission : le même pour la compta
// (`finance/expense_reports`) et pour la personne qui corrige la sienne
// (`my_expense_reports/edit`). Le compte de charge ne se demande jamais ici :
// c'est la compta qui l'attribue, au traitement.
import { Link, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { centsToInput, formatCents, isUnreadable, toCents, UNREADABLE_AMOUNT } from '../../utils/money'
import {
  Button,
  Card,
  CheckboxField,
  DateField,
  Facts,
  FileField,
  FormActions,
  FormErrors,
  FormSection,
  Money,
  MoneyField,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'
import { blankLine, duplicate, isEmpty, lineCents, toKm, totalCents, type ReportLine } from './lines'

export type ReportFormData = {
  // null = une note qu'on crée.
  id: number | null
  title: string
  mileage: boolean
  beneficiary: string | null
  humanId: string
  legalEntityId: string
  submittedOn: string
  notes: string
  lines: (Omit<ReportLine, 'key' | 'file' | 'id'> & { id: number })[]
}

export type ReportFormChoices = {
  options: { entities: SelectOption[]; teams: SelectOption[]; docKinds: SelectOption[] }
  rateCents: number
  today: string
}

type Props = ReportFormChoices & {
  report: ReportFormData
  // Les bénéficiaires possibles ; absent = il ne se change pas.
  humans?: SelectOption[]
  // Ce que la note envoie d'office (son type, à la création).
  extra?: Record<string, string>
  url: string
  cancelUrl: string
  // `cancelUrl` mène hors des écrans React (le tableau de bord).
  cancelOutside?: boolean
}

const LABELS: Record<string, string> = {
  humanId: 'Bénéficiaire',
  legalEntityId: 'Structure',
  submittedOn: 'Remise le',
  notes: 'Notes',
  spentOn: 'Date',
  label: 'Libellé',
  amount: 'Montant',
  distance: 'Kilomètres',
  receipt: 'Justificatif',
  base: 'La note',
}

export function ReportForm({ report, options, rateCents, today, humans, extra, url, cancelUrl, cancelOutside }: Props) {
  const { mileage } = report
  const form = useForm({
    humanId: report.humanId,
    legalEntityId: report.legalEntityId,
    submittedOn: report.submittedOn,
    notes: report.notes,
    lines: report.lines.length ? report.lines.map((line): ReportLine => ({ ...line, key: `ligne-${line.id}`, file: null })) : [blankLine(today)],
  })
  // Les lignes enregistrées qu'on retire : Rails les supprime à l'enregistrement.
  const [removed, setRemoved] = useState<number[]>([])
  const { lines } = form.data
  const errors = form.errors as Record<string, string | undefined>

  const setLines = (next: ReportLine[]) => {
    form.setData('lines', next)
    form.clearErrors()
  }
  const change = (index: number, patch: Partial<ReportLine>) => {
    form.setData(
      'lines',
      lines.map((line, i) => (i === index ? { ...line, ...patch } : line)),
    )
    form.clearErrors(...(Object.keys(patch).map((field) => `lines.${index}.${FIELD_ERRORS[field] ?? field}`) as never[]))
  }
  const remove = (index: number) => {
    const { id } = lines[index]
    if (id !== null) setRemoved([...removed, id])
    setLines(lines.filter((_, i) => i !== index))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const problems = checkLines(lines, mileage)
    if (Object.keys(problems).length > 0) {
      form.clearErrors()
      form.setError(problems as never)
      return
    }
    form.transform((data) => ({
      expense_report: {
        ...extra,
        ...(humans ? { human_id: data.humanId } : {}),
        legal_entity_id: data.legalEntityId,
        submitted_on: data.submittedOn,
        notes: data.notes,
        // Numérotées, pas en tableau : avec un fichier, Inertia écrirait
        // `lignes[][id]`, et Rails donnerait l'id d'une ligne à sa voisine.
        // Les retirées à la fin : la place d'une ligne reste celle de l'écran.
        expense_lines_attributes: Object.fromEntries(
          [...data.lines.map((line) => toAttributes(line, mileage)), ...removed.map((id) => ({ id, _destroy: '1' }))].map((line, index) => [index, line]),
        ),
      },
    }))
    if (report.id === null) form.post(url, { preserveScroll: true })
    else form.patch(url, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={(form.isDirty || removed.length > 0) && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="La note" hint={`La structure est celle qui ${humans ? '' : 'te '}doit l’argent. Des dépenses pour deux structures, ce sont deux notes.`}>
          {!humans && <Facts items={[{ label: 'Bénéficiaire', value: report.beneficiary }]} />}
          <div className="ui-form-row">
            {humans && (
              <SearchableSelect
                label="Bénéficiaire"
                options={humans}
                value={form.data.humanId}
                placeholder="Choisir une personne"
                error={errors.humanId}
                onChange={(value) => {
                  form.setData('humanId', value)
                  form.clearErrors('humanId')
                }}
              />
            )}
            <SearchableSelect
              label="Structure"
              options={options.entities}
              value={form.data.legalEntityId}
              error={errors.legalEntityId}
              onChange={(value) => {
                form.setData('legalEntityId', value)
                form.clearErrors('legalEntityId')
              }}
            />
            <DateField label="Remise le" value={form.data.submittedOn} error={errors.submittedOn} onChange={(event) => form.setData('submittedOn', event.target.value)} />
          </div>
          <TextArea label="Notes" rows={2} value={form.data.notes} hint="Ce que la compta doit savoir avant de la traiter." onChange={(event) => form.setData('notes', event.target.value)} />
        </FormSection>

        <FormSection
          title={mileage ? 'Les trajets' : 'Les dépenses'}
          hint={
            mileage
              ? 'Une ligne par trajet. Le montant se calcule : kilomètres × indemnité du jour du trajet. Un trajet qui revient ? Duplique-le, il ne reste qu’à changer la date.'
              : 'Une ligne par ticket, avec sa photo ou la mention « Fourni sur papier ». Une ligne ajoutée reprend la date et le pôle de la précédente.'
          }
        >
          {lines.map((line, index) => (
            <LineCard
              key={line.key}
              line={line}
              index={index}
              mileage={mileage}
              rateCents={rateCents}
              options={options}
              error={(field) => errors[`lines.${index}.${field}`]}
              onChange={(patch) => change(index, patch)}
              onDuplicate={() => setLines(duplicate(lines, index))}
              onRemove={() => remove(index)}
            />
          ))}
          <div className="ui-form-act">
            <Button icon="plus" onClick={() => setLines([...lines, blankLine(today, lines[lines.length - 1])])}>
              {mileage ? 'Ajouter un trajet' : 'Ajouter une dépense'}
            </Button>
            <span aria-live="polite">
              {mileage ? 'Total estimé' : 'Total'} : <Money cents={totalCents(lines, mileage, rateCents)} strong />
            </span>
          </div>
        </FormSection>

        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer la note
          </Button>
          {cancelOutside ? (
            <Button variant="ghost" href={cancelUrl}>
              Annuler
            </Button>
          ) : (
            <Link className="ui-btn ui-btn-g" href={cancelUrl}>
              Annuler
            </Link>
          )}
        </FormActions>
      </form>
    </>
  )
}

// Le champ de l'écran → la clé de son erreur, quand elles diffèrent.
const FIELD_ERRORS: Record<string, string> = { file: 'receipt', receiptOnPaper: 'receipt' }

// Ce que Rails ne peut pas dire ligne par ligne : un montant illisible, et une
// ligne sans libellé, qu'il laisserait tomber en silence.
function checkLines(lines: ReportLine[], mileage: boolean): Record<string, string> {
  const problems: Record<string, string> = {}
  lines.forEach((line, index) => {
    if (isEmpty(line)) return
    if (line.label.trim() === '') problems[`lines.${index}.label`] = mileage ? 'Dis où tu es allé·e, ou pourquoi.' : 'Dis ce que tu as acheté.'
    if (!mileage && isUnreadable(line.amount)) problems[`lines.${index}.amount`] = UNREADABLE_AMOUNT
    if (mileage && line.distance.trim() !== '' && toKm(line.distance) === null) {
      problems[`lines.${index}.distance`] = 'Je ne lis pas ce nombre. Écris-le comme « 84 » ou « 12,5 ».'
    }
  })
  return problems
}

function toAttributes(line: ReportLine, mileage: boolean) {
  const common = {
    ...(line.id === null ? {} : { id: line.id }),
    spent_on: line.spentOn,
    label: line.label,
    supplier_name: line.supplierName,
    team_id: line.teamId,
  }
  if (mileage) return { ...common, distance_in_km: String(toKm(line.distance) ?? '') }
  return {
    ...common,
    amount_in_euros: centsToInput(toCents(line.amount)),
    doc_kind: line.docKind,
    receipt_on_paper: line.receiptOnPaper ? '1' : '0',
    ...(line.file ? { receipt: line.file } : {}),
  }
}

function LineCard({
  line,
  index,
  mileage,
  rateCents,
  options,
  error,
  onChange,
  onDuplicate,
  onRemove,
}: {
  line: ReportLine
  index: number
  mileage: boolean
  rateCents: number
  options: ReportFormChoices['options']
  error: (field: string) => string | undefined
  onChange: (patch: Partial<ReportLine>) => void
  onDuplicate: () => void
  onRemove: () => void
}) {
  const title = `${mileage ? 'Trajet' : 'Dépense'} ${index + 1}`
  return (
    <Card title={title}>
      <div className="ui-form">
        <div className="ui-form-row">
          <TextField
            label={mileage ? 'Trajet ou motif' : 'Dépense'}
            placeholder={mileage ? 'Yvoir → Gembloux, pépinière' : 'Visserie, sacs de terreau…'}
            value={line.label}
            error={error('label')}
            onChange={(event) => onChange({ label: event.target.value })}
          />
          <DateField
            label="Date"
            value={line.spentOn}
            error={error('spentOn')}
            // L'indemnité suit la date : celle de la ligne ne vaut plus.
            onChange={(event) => onChange({ spentOn: event.target.value, rateCents: null })}
          />
          {mileage ? (
            <TextField
              label="Kilomètres"
              inputMode="decimal"
              value={line.distance}
              error={error('distance')}
              hint={`${formatCents(line.rateCents ?? rateCents)} par km, soit ${formatCents(lineCents(line, true, rateCents))}`}
              onChange={(event) => onChange({ distance: event.target.value })}
            />
          ) : (
            <MoneyField label="Montant" value={line.amount} error={error('amount')} onChange={(event) => onChange({ amount: event.target.value })} />
          )}
        </div>
        <div className="ui-form-row">
          <TextField label={mileage ? 'Structure visitée' : 'Fournisseur'} value={line.supplierName} onChange={(event) => onChange({ supplierName: event.target.value })} />
          <SearchableSelect label="Pôle" options={options.teams} value={line.teamId} clearable placeholder="Aucun pôle" onChange={(teamId) => onChange({ teamId })} />
          {!mileage && (
            <SearchableSelect label="Pièce" options={options.docKinds} value={line.docKind} clearable placeholder="Ticket ou facture" onChange={(docKind) => onChange({ docKind })} />
          )}
        </div>
        {!mileage && (
          <div className="ui-form-row">
            <FileField
              label="Justificatif"
              accept="image/*,application/pdf"
              error={error('receipt')}
              hint={<ReceiptHint line={line} />}
              onFiles={(files) => onChange({ file: files[0] ?? null })}
            />
            <CheckboxField label="Fourni sur papier" checked={line.receiptOnPaper} onChange={(event) => onChange({ receiptOnPaper: event.target.checked })} />
          </div>
        )}
        <div className="ui-form-act">
          <Button small icon="copy" onClick={onDuplicate} aria-label={`Dupliquer : ${title}`}>
            Dupliquer
          </Button>
          <Button small variant="ghost" icon="trash" onClick={onRemove} aria-label={`Retirer : ${title}`}>
            Retirer
          </Button>
        </div>
      </div>
    </Card>
  )
}

function ReceiptHint({ line }: { line: ReportLine }) {
  if (line.file) return <>{line.file.name} partira avec la note.</>
  if (!line.receipt) return <>Une photo ou un PDF.</>
  return (
    <>
      <a href={line.receipt.url} target="_blank" rel="noopener">
        {line.receipt.name}
      </a>{' '}
      est déjà là ; un nouveau fichier le remplace.
    </>
  )
}
