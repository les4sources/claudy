// LA BALANCE DES TIERS (Michael, 2026-10-30) : à une date, le solde de chaque
// fournisseur ou de chaque client. Un compte ouvre son grand livre, filtré sur
// ce tiers. Rendu par `Finance::ThirdPartyBalanceController#index`.
import { Head } from '@inertiajs/react'

import { Amount, column, parts } from '../../../components/finance/Amount'
import { EntityFilter } from '../../../components/finance/Books'
import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { CheckboxField, DateField, Empty, Notice, PageHeader, Segmented, Stat, Stats, Table, type Column, type Segment } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type PartyRow = {
  id: number | null
  name: string
  accounts: { code: string; label: string; url: string }[]
  openingCents: number
  debitCents: number
  creditCents: number
  dueCents: number
  detail: string
}

export type Props = {
  guide: GuideProps
  side: 'suppliers' | 'customers'
  sides: Segment[]
  entities: Segment[]
  entityName: string | null
  asOf: string
  asOfLabel: string
  showSettled: boolean
  codes: string[]
  owedCents: number
  advancesCents: number
  openCount: number
  unassigned: { dueCents: number; detail: string; codes: string[] } | null
  rows: PartyRow[]
  totalDueCents: number
}

export default function Index({ guide, side, sides, entities, entityName, asOf, asOfLabel, showSettled, codes, owedCents, advancesCents, openCount, unassigned, rows, totalDueCents }: Props) {
  const suppliers = side === 'suppliers'
  const owed = rows.filter((row) => row.dueCents > 0)
  const advances = rows.filter((row) => row.dueCents < 0)
  return (
    <>
      <Head title="Balance tiers" />
      <PageHeader dense title="Balance tiers" phrase={suppliers ? 'Ce qu’on doit à chaque fournisseur.' : 'Ce que chaque client nous doit.'} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-tags">
          <Segmented label="Fournisseurs ou clients" items={sides} />
          <EntityFilter entities={entities} />
        </div>
        <FilterForm key={`${asOf}|${showSettled}`} compact label="Choisir la date" submitLabel="Afficher" values={{ as_of: asOf, settled: showSettled ? '1' : '' }}>
          {(draft, set) => (
            <>
              <DateField label="Solde au" value={draft.as_of} onChange={(event) => set('as_of')(event.target.value)} />
              <CheckboxField label="Afficher les tiers soldés" checked={draft.settled === '1'} onChange={(event) => set('settled')(event.target.checked ? '1' : '')} />
            </>
          )}
        </FilterForm>
        <Stats label="En résumé">
          <Stat label={suppliers ? 'Nous devons' : 'On nous doit'} value={<Amount cents={owedCents} detail={dueDetail(suppliers ? 'Nous devons' : 'On nous doit', owed)} />} />
          <Stat label={suppliers ? 'Avances versées' : 'Avances reçues'} value={<Amount cents={advancesCents} detail={dueDetail('Avances', advances, -1)} />} />
          <Stat label="Tiers avec un solde" value={openCount} sub={[codes.length > 0 && `Comptes ${codes.join(', ')}`, entityName ?? 'toutes les structures'].filter(Boolean).join(' · ')} />
        </Stats>
        {unassigned && (
          <Notice tone="todo" title={`${formatCents(unassigned.dueCents)} sans tiers`}>
            <Amount cents={unassigned.dueCents} detail={column(unassigned.detail, 'solde')} /> :            sur {unassigned.codes.join(', ')}, on ne sait pas à qui. Retrouve ces lignes au grand livre (ligne « (sans tiers) ») et leur pièce.
          </Notice>
        )}
        {rows.length === 0 ? (
          codes.length === 0 ? (
            <Empty title={`Aucun compte ${suppliers ? '44' : '40'} dans le plan comptable`}>Ajoute-le dans les réglages de la comptabilité.</Empty>
          ) : (
            <Empty title={`Aucun ${suppliers ? 'fournisseur' : 'client'} avec un solde au ${asOfLabel}`}>
              {suppliers
                ? 'Tout est payé à cette date.'
                : 'Les séjours se ventilent en produits à l’encaissement, sans compte client par personne : seules les factures de vente laissent un solde ici.'}
            </Empty>
          )
        ) : (
          <>
            <section className="ui-card ui-list-card" aria-label="Les tiers">
              <Table
                caption={`Balance tiers au ${asOfLabel}`}
                columns={COLUMNS}
                rows={rows}
                rowKey={(row) => row.id ?? 'sans-tiers'}
                totals={{ label: 'Total', values: { due: <Amount cents={totalDueCents} detail={dueDetail('Solde de tous les tiers', rows)} strong /> } }}
              />
            </section>
            <p className="ui-hint">
              {suppliers ? 'Solde = ce qu’on doit au fournisseur ; « avance » quand on a payé plus que facturé.' : 'Solde = ce que le client nous doit ; « avance » quand il a payé d’avance.'}
            </p>
          </>
        )}
      </div>
    </>
  )
}

const dueDetail = (title: string, rows: PartyRow[], sign = 1) => parts(title, rows.map((row) => [row.name, sign * row.dueCents, sign === 1 ? column(row.detail, 'solde') : opposite(row.detail)]), 'Tiers par tiers')

// Une avance se lit dans l'autre sens que le solde.
const opposite = (url: string) => column(url.includes('sens=credit') ? url.replace('sens=credit', 'sens=debit') : `${url}&sens=credit`, 'solde')

const amount = (cents: number, detail: string) => (cents > 0 ? <Amount cents={cents} detail={detail} /> : null)

const COLUMNS: Column<PartyRow>[] = [
  { key: 'name', label: 'Tiers', render: (row) => <b>{row.name}</b> },
  {
    key: 'accounts',
    label: 'Comptes',
    render: (row) => (
      <span className="ui-bk-codes">
        {row.accounts.map((account) => (
          <a key={account.code} href={account.url} title={`Grand livre de ${account.label} pour ce tiers`}>
            {account.code}
          </a>
        ))}
      </span>
    ),
  },
  { key: 'opening', label: 'Ouverture', align: 'right', render: (row) => <Amount cents={row.openingCents} detail={column(row.detail, 'report')} /> },
  { key: 'debit', label: 'Débit', align: 'right', render: (row) => amount(row.debitCents, column(row.detail, 'debit')) },
  { key: 'credit', label: 'Crédit', align: 'right', render: (row) => amount(row.creditCents, column(row.detail, 'credit')) },
  {
    key: 'due',
    label: 'Solde',
    align: 'right',
    mobile: 'aside',
    render: (row) => (row.dueCents < 0 ? <span className="ui-nowrap"><Amount cents={-row.dueCents} detail={opposite(row.detail)} /> d’avance</span> : <Amount cents={row.dueCents} detail={column(row.detail, 'solde')} strong />),
  },
]
