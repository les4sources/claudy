// Comptabilité › Clôture › TVA › Listing clients (Michael, 2026-12-22) : les
// clients assujettis de l'année, à déposer dans Intervat pour le 31 mars.
// Rendu par `Finance::VatListingsController#show`.
import { Head } from '@inertiajs/react'

import { Amount, parts } from '../../../components/finance/Amount'
import { NoVatEntity, VatFilters, VatHeader, type VatScope } from '../../../components/finance/VatHeader'
import { ActionButton, Card, Code, Empty, Notice, Status, Table, type Column } from '../../../components/ui'

export type Row = {
  id: number | null
  name: string
  vatNumber: string | null
  baseCents: number
  vatCents: number
  state: 'listed' | 'small' | 'exempt' | 'foreign' | 'no_number'
  stateLabel: string
  details: { base: string; vat: string }
}

export type Props = VatScope & {
  year: number
  dueLabel: string
  rows: Row[]
  listed: { count: number; baseCents: number; vatCents: number }
  pendingCount: number
  exemptUrl: string
  params: { legalEntityId?: number; year: number }
}

export default function Show({ year, dueLabel, rows, listed, pendingCount, exemptUrl, params, ...scope }: Props) {
  const toggle = (row: Row, exempt: boolean) => (
    <ActionButton href={exemptUrl} method="patch" data={{ legal_entity_id: params.legalEntityId, year: params.year, third_party_id: row.id, vat_exempt: exempt }} small variant="ghost">
      {exempt ? 'Écarter (art. 44)' : 'Reprendre'}
    </ActionButton>
  )
  const toList = rows.filter((row) => row.state === 'listed')
  const listedBy = (title: string, key: 'base' | 'vat') => parts(title, toList.map((row) => [row.name, row[`${key}Cents`], row.details[key]]), 'Client par client')
  const columns: Column<Row>[] = [
    { key: 'name', label: 'Client', render: (r) => (r.id ? <a href={`/finance/third_parties/${r.id}/edit`}>{r.name}</a> : r.name) },
    { key: 'number', label: 'Numéro de TVA', render: (r) => (r.vatNumber ? <Code>{r.vatNumber}</Code> : <span className="ui-muted">Aucun</span>) },
    { key: 'base', label: 'Hors TVA', align: 'right', mobile: 'aside', render: (r) => <Amount cents={r.baseCents} detail={r.details.base} /> },
    { key: 'vat', label: 'TVA', align: 'right', render: (r) => <Amount cents={r.vatCents} detail={r.details.vat} /> },
    { key: 'state', label: 'Listing', mobile: 'bare', render: (r) => <Status kind={r.state === 'listed' ? 'ok' : r.state === 'no_number' ? 'todo' : 'off'} label={r.stateLabel} /> },
    {
      key: 'actions',
      label: 'Gestes',
      actions: true,
      render: (r) => (r.id && r.state === 'exempt' ? toggle(r, false) : r.id && (r.state === 'listed' || r.state === 'small') ? toggle(r, true) : null),
    },
  ]
  return (
    <>
      <Head title="Listing clients TVA" />
      <div className="ui-stack">
        <VatHeader scope={scope} title="Listing clients" phrase="Les clients belges assujettis à qui nous avons vendu plus de 250 € hors TVA dans l’année." />
        {scope.entities.length === 0 ? (
          <NoVatEntity settingsUrl={scope.settingsUrl} />
        ) : (
          <>
            <VatFilters scope={scope} />
            {pendingCount > 0 && (
              <Notice tone="todo">{`${pendingCount} vente${pendingCount > 1 ? 's' : ''} de ${year} attend${pendingCount > 1 ? 'ent' : ''} encore ${pendingCount > 1 ? 'leur' : 'son'} régime : précise-le dans la déclaration du trimestre.`}</Notice>
            )}
            <Notice title={listed.count > 0 ? `${listed.count} client${listed.count > 1 ? 's' : ''} à reprendre` : 'Listing « néant »'}>
              {listed.count > 0
                ? `À déposer dans Intervat pour le ${dueLabel}.`
                : `Aucun client à reprendre pour ${year}. Le listing se dépose quand même, « néant », pour le ${dueLabel}.`}
            </Notice>
            <Card title={`Clients de ${year}`} sub="Un client qui ne fait que des opérations exemptées (article 44) ne se déclare pas, même avec un numéro belge">
              <Table
                columns={columns}
                rows={rows}
                rowKey={(r) => r.id ?? 'sans-tiers'}
                empty={<Empty title="Aucune vente en Belgique">Le grand livre n’a aucune facture de vente cette année-là.</Empty>}
                totals={{ label: 'Total à reprendre', values: { base: <Amount cents={listed.baseCents} detail={listedBy('Hors TVA à reprendre', 'base')} strong />, vat: <Amount cents={listed.vatCents} detail={listedBy('TVA à reprendre', 'vat')} strong /> } }}
              />
            </Card>
          </>
        )}
      </div>
    </>
  )
}
