// RATTACHER des écritures de vente déjà au grand livre à leur facture. Rien ne
// s'écrit : la facture pointe l'écriture, et les virements déjà au 400000 du
// client deviennent ses paiements. Rendu par
// `Finance::SalesInvoicesController#attachable`.
import { Head, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Badge, Button, Empty, Money, Notice, PageHeader, SearchableSelect, Segmented, TextField, type Segment, type SelectOption } from '../../../components/ui'
import { plural } from '../../../utils/plural'

type Entry = {
  id: number
  reference: string
  date: string
  label: string
  // Pourquoi elle ne se rattache pas.
  error: string | null
  number: string
  totalCents: number | null
  creditNote: boolean
  thirdParty: string | null
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  years: Segment[]
  entity: string
  year: number
  ready: number
  entries: Entry[]
  thirdParties: SelectOption[]
  urls: { index: string; attach: string; attachAll: string }
}

export default function Attachable({ guide, entities, years, entity, year, ready, entries, thirdParties, urls }: Props) {
  const title = 'Rattacher des écritures de vente'
  return (
    <>
      <Head title={title} />
      <PageHeader dense crumbs={[{ label: 'Ventes', href: urls.index }, { label: title }]} title={title} phrase={`${plural(entries.length, 'écriture')} de ${year} sans facture au registre chez ${entity}.`} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Segmented label="Structure" items={entities} />
        <Segmented label="Année" items={years} />
        <Notice
          title={`${plural(ready, 'écriture')} se ${ready > 1 ? 'lisent seules' : 'lit seule'}`}
          action={
            ready > 0 && (
              <ActionButton
                href={urls.attachAll}
                small
                confirm={{ title: `Rattacher ${plural(ready, 'écriture')} au registre des ventes ?`, text: `Celles de ${entity} dont le numéro et le client se lisent.`, confirmLabel: 'Rattacher' }}
              >
                Rattacher les lisibles
              </ActionButton>
            )
          }
        >
          Le numéro est en tête du libellé et le client sur le 400000. Rattacher ne passe aucune écriture : les virements déjà imputés au client qui citent le numéro, sinon le seul du montant
          exact, deviennent les paiements de la facture.
        </Notice>
        {entries.length === 0 ? (
          <Empty title="Tout est rattaché">Toutes les écritures de vente de cette année ont leur facture au registre.</Empty>
        ) : (
          <div className="ui-bk-entries">
            {entries.map((entry) => (
              <AttachRow key={entry.id} entry={entry} thirdParties={thirdParties} url={urls.attach} />
            ))}
          </div>
        )}
      </div>
    </>
  )
}

function AttachRow({ entry, thirdParties, url }: { entry: Entry; thirdParties: SelectOption[]; url: string }) {
  const form = useForm({ number: entry.number, thirdPartyId: '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform(({ number, thirdPartyId }) => ({ journal_entry_id: entry.id, number, third_party_id: thirdPartyId }) as never)
    form.post(url, { preserveScroll: true })
  }
  const what = `${entry.reference}, ${entry.label}`
  return (
    <form className="ui-bk-entry ui-bk-attach" onSubmit={submit} aria-label={what}>
      <div className="ui-bk-entry-m">
        <strong>{entry.label}</strong>
        <span className="ui-bk-entry-p">
          {entry.reference} · {entry.date}
          {entry.thirdParty && ` · ${entry.thirdParty}`}
        </span>
        {entry.creditNote && <Badge>Note de crédit</Badge>}
      </div>
      {entry.error ? (
        <p className="ui-bk-entry-p is-late">{entry.error}</p>
      ) : (
        <>
          <Money cents={entry.totalCents ?? 0} strong />
          <TextField label="Numéro" required value={form.data.number} placeholder="2026-…" autoComplete="off" onChange={(event) => form.setData('number', event.target.value)} />
          {!entry.thirdParty && (
            <SearchableSelect label="Client" options={thirdParties} value={form.data.thirdPartyId} placeholder="Choisis le client" onChange={(thirdPartyId) => form.setData('thirdPartyId', thirdPartyId)} />
          )}
          <Button type="submit" loading={form.processing} disabled={!form.data.number.trim() || (!entry.thirdParty && !form.data.thirdPartyId)}>
            Rattacher
          </Button>
        </>
      )}
    </form>
  )
}
