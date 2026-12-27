// LES IMMOBILISATIONS : le registre des biens amortis d'une structure, et les
// dotations d'un exercice passées d'un geste. Rendu par
// `Finance::FixedAssetsController#index`.
import { Head, Link } from '@inertiajs/react'

import { EntityFilter } from '../../../components/finance/Books'
import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Card, Empty, Money, Notice, PageHeader, SearchableSelect, Status, Table, type Column, type Segment, type SelectOption } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Year = { id: number; label: string; endsOn: string; closed: boolean; due: { count: number; cents: number; catchUps: number } }
type Asset = {
  id: number
  name: string
  accountCode: string
  teamName: string | null
  disposedOn: string | null
  acquiredOn: string
  acquisitionCents: number
  usefulLifeYears: number
  depreciatedCents: number
  netCents: number
  doneCents: number | null
  dueCents: number
  editUrl: string
  cancelUrl: string | null
}
type Check = { code: string; name: string; registryCents: number; ledgerCents: number }

export type Props = {
  guide: GuideProps
  entities: Segment[]
  entityName: string | null
  years: SelectOption[]
  year: Year | null
  assets: Asset[]
  totals: { acquisitionCents: number; depreciatedCents: number; netCents: number }
  ledgerCheck: Check[]
  urls: { new: string; depreciate: string }
}

export default function Index({ guide, entities, entityName, years, year, assets, totals, ledgerCheck, urls }: Props) {
  return (
    <>
      <Head title="Immobilisations" />
      <PageHeader
        dense
        title="Immobilisations"
        phrase="Les biens qui servent plusieurs années, et la part que chaque exercice en porte."
        actions={
          <Link className="ui-btn" href={urls.new}>
            Nouvelle immobilisation
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <EntityFilter entities={entities} />
        {year && (
          <FilterForm key={year.id} compact label="Choisir l’exercice" submitLabel="Afficher" values={{ fiscal_year_id: String(year.id) }}>
            {(draft, set) => <SearchableSelect label="Exercice" options={years} value={draft.fiscal_year_id} onChange={set('fiscal_year_id')} />}
          </FilterForm>
        )}
        {year && <Depreciations year={year} url={urls.depreciate} />}
        {assets.length === 0 ? (
          <Empty title={`Aucune immobilisation au registre${entityName ? ` de ${entityName}` : ''}`}>
            Un bien qui sert plusieurs années (mobilier, machines, véhicule) s’amortit sur sa durée d’utilisation : inscris-le ici pour que chaque exercice porte sa part.
          </Empty>
        ) : (
          <section className="ui-card ui-list-card" aria-label="Le registre">
            <Table
              caption="Le registre des immobilisations"
              columns={columns(year)}
              rows={assets}
              rowKey={(asset) => asset.id}
              totals={{
                label: 'Total',
                values: {
                  value: <Money cents={totals.acquisitionCents} strong />,
                  depreciated: <Money cents={totals.depreciatedCents} strong />,
                  net: <Money cents={totals.netCents} strong />,
                },
              }}
            />
          </section>
        )}
        {year && ledgerCheck.length > 0 && (
          <Card
            title="Le registre face au grand livre"
            sub={`Au ${year.endsOn}. Un écart, c’est un bien acheté qui n’est pas au registre (ou l’inverse), ou des amortissements passés ailleurs.`}
          >
            <Table caption="Le registre face au grand livre" columns={CHECKS} rows={ledgerCheck} rowKey={(check) => check.code} />
          </Card>
        )}
      </div>
    </>
  )
}

const depreciations = (count: number) => (count === 1 ? '1 dotation' : `${count} dotations`)

function Depreciations({ year, url }: { year: Year; url: string }) {
  const { due } = year
  const title = `Dotations de l’exercice ${year.label}`
  if (due.count === 0) {
    return (
      <Notice tone="ok" title={title}>
        {year.closed ? 'Exercice clôturé : ses dotations sont définitives.' : 'Tout est doté pour cet exercice.'}
      </Notice>
    )
  }
  const amount = formatCents(due.cents)
  return (
    <Notice
      tone="todo"
      title={title}
      action={
        !year.closed && (
          <ActionButton
            variant="primary"
            href={url}
            data={{ fiscal_year_id: year.id }}
            confirm={{ title: `Passer ${depreciations(due.count)} ?`, text: `${amount} au ${year.endsOn}. Une dotation se contre-passe tant que l’exercice est ouvert.`, confirmLabel: 'Passer' }}
          >
            Passer les dotations {year.label}
          </ActionButton>
        )
      }
    >
      {depreciations(due.count)} à passer au {year.endsOn}, pour {amount}.
      {due.catchUps > 0 && ` Dont ${due.catchUps} avec un rattrapage d’années non amorties : vérifie « Déjà amorti avant Claudy ».`}
    </Notice>
  )
}

const columns = (year: Year | null): Column<Asset>[] => [
  {
    key: 'name',
    label: 'Bien',
    render: (asset) => (
      <>
        <Link className="ui-row-t" href={asset.editUrl}>
          {asset.name}
        </Link>
        <span className="ui-bk-under">{[asset.accountCode, asset.teamName].filter(Boolean).join(' · ')}</span>
        {asset.disposedOn && <Status kind="off" label={`Sorti le ${asset.disposedOn}`} />}
      </>
    ),
  },
  { key: 'acquired', label: 'Acquis le', render: (asset) => asset.acquiredOn },
  { key: 'value', label: 'Valeur', align: 'right', render: (asset) => <Money cents={asset.acquisitionCents} /> },
  { key: 'life', label: 'Durée', align: 'right', render: (asset) => (asset.usefulLifeYears === 1 ? '1 an' : `${asset.usefulLifeYears} ans`) },
  { key: 'depreciated', label: 'Amorti', align: 'right', render: (asset) => <Money cents={asset.depreciatedCents} /> },
  { key: 'net', label: 'Valeur nette', align: 'right', mobile: 'aside', render: (asset) => <Money cents={asset.netCents} strong /> },
  { key: 'depreciation', label: year ? `Dotation ${year.label}` : 'Dotation', align: 'right', render: (asset) => <Depreciation asset={asset} year={year} /> },
]

function Depreciation({ asset, year }: { asset: Asset; year: Year | null }) {
  if (asset.doneCents === null) {
    if (asset.dueCents <= 0) return '—'
    return (
      <>
        <Money cents={asset.dueCents} />
        <span className="ui-bk-under">à passer</span>
      </>
    )
  }
  return (
    <>
      <Money cents={asset.doneCents} />
      {asset.cancelUrl && year ? (
        <div className="ui-bk-gestures is-line">
          <ActionButton
            small
            variant="ghost"
            href={asset.cancelUrl}
            confirm={{ title: `Annuler la dotation ${year.label} ?`, text: `Celle de « ${asset.name} » sera contre-passée.`, confirmLabel: 'Contre-passer', cancelLabel: 'Garder', danger: true }}
          >
            Annuler
          </ActionButton>
        </div>
      ) : (
        <span className="ui-bk-under">passée</span>
      )}
    </>
  )
}

const CHECKS: Column<Check>[] = [
  {
    key: 'account',
    label: 'Compte',
    render: (check) => (
      <>
        <span className="ui-bk-code">{check.code}</span> {check.name}
      </>
    ),
  },
  { key: 'registry', label: 'Registre', align: 'right', render: (check) => <Money cents={check.registryCents} /> },
  { key: 'ledger', label: 'Grand livre', align: 'right', render: (check) => <Money cents={check.ledgerCents} /> },
  {
    key: 'gap',
    label: 'Écart',
    align: 'right',
    mobile: 'aside',
    render: (check) => (check.ledgerCents === check.registryCents ? <Status kind="ok" label="Identique" /> : <Money cents={check.ledgerCents - check.registryCents} strong />),
  },
]
