// UNE ÉCHÉANCE : son état et le geste qui la fait avancer, son paiement, ce qui
// s'écarte de la règle, et la règle pour mémoire. Rendu par
// `Finance::ComplianceDeadlinesController#show`.
import { Head, Link, router, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import type { DeadlineRow } from '../../../components/finance/deadline'
import {
  ActionButton,
  Button,
  Card,
  DateField,
  Facts,
  FileField,
  FormActions,
  FormErrors,
  PageHeader,
  SearchableSelect,
  Status,
  TextArea,
  UnsavedGuard,
  type SelectOption,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { keepScroll } from '../../../utils/visits'

type Deadline = DeadlineRow & { dueOn: string; note: string; settledByInvoice: boolean; subtitle: string; proof: { name: string; url: string } | null }
type Invoice = { supplier: string; totalCents: number; paid: boolean; status: string; url: string }

export type Props = {
  deadline: Deadline
  invoice: Invoice | null
  invoices: SelectOption[]
  rule: { title: string; frequency: string; instructions: string | null; recipients: string | null }
  urls: { index: string; obligation: string; update: string; reopen: string; notApplicable: string; payables: string }
}

export default function Show({ deadline, invoice, invoices, rule, urls }: Props) {
  return (
    <>
      <Head title={deadline.title} />
      <PageHeader
        dense
        crumbs={[{ label: 'Échéancier', href: urls.index }, { label: deadline.title }]}
        title={deadline.title}
        phrase={deadline.subtitle}
        actions={<Gestures deadline={deadline} linked={invoice !== null} urls={urls} />}
      />
      <div className="ui-bk-split">
        <div className="ui-stack">
          <Card title={deadline.date}>
            <p className="ui-bk-inline">
              <Status kind={deadline.status.kind} label={deadline.status.label} />
              {deadline.timing && <span className={deadline.late ? 'ui-acc-late' : undefined}>{deadline.timing}</span>}
            </p>
          </Card>
          {deadline.payment && <Payment deadline={deadline} invoice={invoice} invoices={invoices} urls={urls} />}
          <FollowUp key={`${deadline.dueOn}-${deadline.proof?.url}`} deadline={deadline} url={urls.update} />
        </div>
        <Card title="La règle">
          <div className="ui-stack">
            <Facts
              items={[
                { label: 'Obligation', value: rule.title },
                { label: 'Rythme', value: rule.frequency },
                { label: 'Rappels à', value: rule.recipients ?? 'Personne : déclare un responsable ou des destinataires comptables' },
              ]}
            />
            {rule.instructions && (
              <div>
                <h3 className="ui-h3">Mode opératoire</h3>
                <p className="ui-body ui-bk-pre">{rule.instructions}</p>
              </div>
            )}
            <Link className="ui-card-link" href={urls.obligation}>
              Modifier la règle
            </Link>
          </div>
        </Card>
      </div>
    </>
  )
}

function Gestures({ deadline, linked, urls }: { deadline: Deadline; linked: boolean; urls: Props['urls'] }) {
  if (!deadline.open) return deadline.settledByInvoice ? null : <ActionButton href={urls.reopen}>Rouvrir</ActionButton>
  if (linked) return null
  return (
    <>
      {deadline.startUrl && <ActionButton href={deadline.startUrl}>En cours</ActionButton>}
      <ActionButton href={urls.notApplicable}>Sans objet</ActionButton>
      {deadline.doneUrl && (
        <ActionButton variant="primary" icon="check" href={deadline.doneUrl}>
          Fait
        </ActionButton>
      )}
    </>
  )
}

// L'échéance se solde par sa facture : on la lie (ou on l'encode d'ici), et c'est
// le rapprochement bancaire de la facture qui la fait passer à « Fait ».
function Payment({ deadline, invoice, invoices, urls }: Pick<Props, 'deadline' | 'invoice' | 'invoices' | 'urls'>) {
  if (!invoice) return <MissingInvoice encodeUrl={deadline.encodeUrl} invoices={invoices} updateUrl={urls.update} />
  return (
    <Card title="Paiement">
      <div className="ui-stack">
        <div className="ui-bk-inline">
          <span>
            <a className="ui-row-t" href={invoice.url}>
              {invoice.supplier}, {formatCents(invoice.totalCents)}
            </a>
            <small className="ui-xp-sub">{invoice.status}</small>
          </span>
          {!invoice.paid && (
            <ActionButton small href={urls.update} method="patch" data={{ compliance_deadline: { purchase_invoice_id: '' } }}>
              Détacher
            </ActionButton>
          )}
        </div>
        {!invoice.paid && (
          <p className="ui-body">
            La facture est dans <a href={urls.payables}>« À payer »</a> : une fois rapprochée de sa ligne bancaire, cette échéance sera faite d’elle-même.
          </p>
        )}
      </div>
    </Card>
  )
}

function MissingInvoice({ encodeUrl, invoices, updateUrl }: { encodeUrl: string | null; invoices: SelectOption[]; updateUrl: string }) {
  const [chosen, setChosen] = useState('')
  return (
    <Card title="Paiement">
      <div className="ui-stack">
        <p className="ui-body">
          Aucune facture liée. Encode l’avertissement ou la facture reçue : elle rejoindra « À payer » et soldera cette échéance une fois payée.
        </p>
        {encodeUrl && (
          <div>
            <Button href={encodeUrl}>Encoder la facture</Button>
          </div>
        )}
        {invoices.length > 0 && (
          <form
            className="ui-bk-inline"
            onSubmit={(event) => {
              event.preventDefault()
              if (chosen) router.patch(updateUrl, { compliance_deadline: { purchase_invoice_id: chosen } }, keepScroll)
            }}
          >
            <SearchableSelect
              label="Ou lier une facture déjà encodée"
              clearable
              options={invoices}
              value={chosen}
              placeholder="Chercher une facture…"
              onChange={setChosen}
            />
            <Button type="submit" disabled={!chosen}>
              Lier
            </Button>
          </form>
        )}
      </div>
    </Card>
  )
}

function FollowUp({ deadline, url }: { deadline: Deadline; url: string }) {
  const form = useForm<{ dueOn: string; note: string; proof: File | null }>({ dueOn: deadline.dueOn, note: deadline.note, proof: null })
  const errors = form.errors as Record<string, string | undefined>
  const submit = (event: FormEvent) => {
    event.preventDefault()
    // Un fichier part en multipart, que Rails ne lit qu'en POST : `_method`.
    form.transform(({ dueOn, note, proof }) => ({ _method: 'patch', compliance_deadline: { due_on: dueOn, note, ...(proof && { proof }) } }))
    form.post(url, { preserveScroll: true, onSuccess: () => form.setDefaults() })
  }
  return (
    <Card title="Suivi">
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={{ dueOn: 'Date limite', purchaseInvoice: 'La facture', base: 'L’échéance' }} />
        <DateField
          label="Date limite"
          required
          value={form.data.dueOn}
          error={errors.dueOn}
          hint="Avancée ou reportée pour cette fois seulement : la règle ne change pas."
          onChange={(event) => form.setData('dueOn', event.target.value)}
        />
        <TextArea label="Note" rows={3} value={form.data.note} onChange={(event) => form.setData('note', event.target.value)} />
        <FileField label="Preuve (accusé de dépôt, récépissé, PV…)" onFiles={([file]) => form.setData('proof', file ?? null)} />
        {deadline.proof && (
          <p>
            <a href={deadline.proof.url}>{deadline.proof.name}</a>
          </p>
        )}
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
        </FormActions>
      </form>
    </Card>
  )
}
