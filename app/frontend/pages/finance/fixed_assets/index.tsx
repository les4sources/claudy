// LES IMMOBILISATIONS : le registre des biens amortis d'une structure, et les
// dotations d'un exercice passées d'un geste. Rendu par
// `Finance::FixedAssetsController#index`.
import { Head, Link } from '@inertiajs/react'

import { Amount, parts, type Detail } from '../../../components/finance/Amount'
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
  depreciated: Detail
  netCents: number
  doneCents: number | null
  doneEntryId: number | null
  dueCents: number
  editUrl: string
  cancelUrl: string | null
}
type Check = { code: string; name: string; registryCents: number; ledgerCents: number; shares: { label: string; cents: number }[]; detail: string }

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
        {year && <Depreciations year={year} assets={assets} url={urls.depreciate} />}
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
                  value: <Amount cents={totals.acquisitionCents} detail={parts('Valeur d’acquisition', assets.map((asset) => [asset.name, asset.acquisitionCents, { href: asset.editUrl }]))} strong />,
                  depreciated: <Amount cents={totals.depreciatedCents} detail={parts('Amorti', assets.map((asset) => [asset.name, asset.depreciatedCents, asset.depreciated]))} strong />,
                  net: <Amount cents={totals.netCents} detail={parts('Valeur nette', assets.map((asset) => [asset.name, asset.netCents, netDetail(asset)]))} strong />,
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

function Depreciations({ year, assets, url }: { year: Year; assets: Asset[]; url: string }) {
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
      {depreciations(due.count)} à passer au {year.endsOn}, pour{' '}
      <Amount cents={due.cents} detail={parts(title, assets.map((asset) => [asset.name, asset.dueCents, { href: asset.editUrl }]))} />.
      {due.catchUps > 0 && ` Dont ${due.catchUps} avec un rattrapage d’années non amorties : vérifie « Déjà amorti avant Claudy ».`}
    </Notice>
  )
}

const netDetail = (asset: Asset) =>
  parts('Valeur nette', [['Valeur d’acquisition', asset.acquisitionCents, { href: asset.editUrl }], ['Amorti', asset.depreciatedCents, asset.depreciated, 'minus']], asset.name)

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
  { key: 'depreciated', label: 'Amorti', align: 'right', render: (asset) => <Amount cents={asset.depreciatedCents} detail={asset.depreciated} /> },
  { key: 'net', label: 'Valeur nette', align: 'right', mobile: 'aside', render: (asset) => <Amount cents={asset.netCents} detail={netDetail(asset)} strong /> },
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
      <Amount
        cents={asset.doneCents}
        detail={asset.doneEntryId ? { title: 'Dotation', over: asset.name, rows: [{ key: 'entry', label: 'L’écriture de la dotation', cents: asset.doneCents, entryId: asset.doneEntryId }] } : null}
      />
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

const registryDetail = (check: Check) => parts('Au registre', check.shares.map((share) => [share.label, share.cents]), `${check.code} ${check.name}`)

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
  { key: 'registry', label: 'Registre', align: 'right', render: (check) => <Amount cents={check.registryCents} detail={registryDetail(check)} /> },
  { key: 'ledger', label: 'Grand livre', align: 'right', render: (check) => <Amount cents={check.ledgerCents} detail={check.detail} /> },
  {
    key: 'gap',
    label: 'Écart',
    align: 'right',
    mobile: 'aside',
    render: (check) => (check.ledgerCents === check.registryCents ? <Status kind="ok" label="Identique" /> : <Amount cents={check.ledgerCents - check.registryCents} detail={parts('Écart', [['Grand livre', check.ledgerCents, check.detail], ['Registre', check.registryCents, registryDetail(check), 'minus']], `${check.code} ${check.name}`)} strong />),
  },
]
