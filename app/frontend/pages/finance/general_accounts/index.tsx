// LE PLAN COMPTABLE : la liste numérotée des comptes. Rendu par
// `Finance::GeneralAccountsController#index`. Le nombre d'écritures de l'année
// choisie dit quels comptes ne servent plus ; on les désactive d'ici.
import { Head, Link } from '@inertiajs/react'
import { useState } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Code, Empty, PageHeader, Segmented, Status, Table, TextField, type Column, type Segment } from '../../../components/ui'
import { fold } from '../../../utils/fold'

type Account = {
  id: number
  code: string
  name: string
  natureLabel: string
  reconcilable: boolean
  longTerm: boolean
  active: boolean
  editUrl: string
  activationUrl: string
  entriesCount: number
  ledgerUrl: string
  lastLabel: string | null
  lastLedgerUrl: string | null
  // Ce qui s'en sert hors du grand livre : dit avant de désactiver.
  stillUsedBy: string[]
}

type Sort = { key: string; direction: 'asc' | 'desc'; urls: { key: string; asc: string; desc: string }[] }

export type Props = {
  guide: GuideProps
  year: number
  years: Segment[]
  classes: Segment[]
  filters: Segment[]
  classEmpty: boolean
  accounts: Account[]
  sort: Sort
  urls: { new: string }
}

export default function Index({ guide, year, years, classes, filters, classEmpty, accounts, sort, urls }: Props) {
  const [query, setQuery] = useState('')
  const words = fold(query).split(/\s+/).filter(Boolean)
  const found = accounts.filter((account) => words.every((word) => fold(`${account.code} ${account.name}`).includes(word)))

  return (
    <>
      <Head title="Plan comptable" />
      <PageHeader
        dense
        title="Plan comptable"
        phrase="Les comptes dans lesquels se range chaque montant."
        actions={
          <Link className="ui-btn" href={urls.new}>
            Nouveau compte
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-tags">
          <Segmented label="Année" items={years} />
          <Segmented label="Classe" items={classes} />
          <Segmented label="Utilisation" items={filters} />
        </div>
        {classEmpty ? (
          <Empty title="Aucun compte dans cette classe">
            Lance <Code>rake accounting:seed_reference</Code> pour poser le plan de départ, ou crée le compte qui manque.
          </Empty>
        ) : (
          <>
            <TextField
              label="Chercher un compte"
              type="search"
              value={query}
              placeholder="613 ou honoraires"
              onChange={(event) => setQuery(event.target.value)}
            />
            <section className="ui-card ui-list-card" aria-label="Les comptes">
              <Table
                caption="Le plan comptable"
                columns={columnsFor(year)}
                rows={found}
                rowKey={(account) => account.id}
                sort={{ key: sort.key, direction: sort.direction, hrefFor: (key, direction) => sort.urls.find((url) => url.key === key)?.[direction] ?? '' }}
                empty={<Empty title="Aucun compte ne correspond">Essaie avec un autre mot, ou avec d’autres filtres.</Empty>}
              />
            </section>
          </>
        )}
      </div>
    </>
  )
}

const columnsFor = (year: number): Column<Account>[] => [
  {
    key: 'name',
    label: 'Compte',
    sortKey: 'code',
    render: (account) => (
      <>
        <Link className="ui-row-t" href={account.editUrl}>
          <span className="ui-bk-code">{account.code}</span> {account.name}
        </Link>
        {!account.active && <> <Status kind="off" label="Inactif" /></>}
        {account.stillUsedBy.length > 0 && account.entriesCount === 0 && <span className="ui-bk-under">Sert encore : {account.stillUsedBy.join(', ')}</span>}
      </>
    ),
  },
  { key: 'nature', label: 'Nature', render: (account) => account.natureLabel },
  { key: 'usage', label: 'Usage', render: (account) => [account.reconcilable && 'Lettrable', account.longTerm && 'Prêt à long terme'].filter(Boolean).join(' · ') || '—' },
  {
    key: 'entries',
    label: `Écritures ${year}`,
    sortKey: 'entries',
    align: 'right',
    mobile: 'aside',
    render: (account) =>
      account.entriesCount === 0 ? (
        '0'
      ) : (
        <Link className="ui-card-link" href={account.ledgerUrl} aria-label={`${account.entriesCount} écriture${account.entriesCount > 1 ? 's' : ''} en ${year} au ${account.code}`}>
          {account.entriesCount.toLocaleString('fr-BE')}
        </Link>
      ),
  },
  {
    key: 'last',
    label: 'Dernière écriture',
    sortKey: 'last',
    render: (account) =>
      account.lastLedgerUrl ? (
        <Link className="ui-card-link" href={account.lastLedgerUrl}>
          {account.lastLabel}
        </Link>
      ) : (
        'Jamais'
      ),
  },
  { key: 'actions', label: 'Actions', actions: true, align: 'right', render: (account) => <Activation account={account} /> },
]

// Un geste qui se défait d'un clic : on ne demande confirmation que si quelque
// chose se sert encore du compte.
function Activation({ account }: { account: Account }) {
  const { active, code, stillUsedBy } = account
  return (
    <ActionButton
      small
      variant="ghost"
      method="patch"
      href={account.activationUrl}
      data={{ active: !active }}
      confirm={
        active && stillUsedBy.length > 0
          ? {
              title: `Désactiver le compte ${code} ?`,
              text: `Il sert encore : ${stillUsedBy.join(', ')}. Désactivé, il quitte les listes de choix ; ses écritures restent.`,
              confirmLabel: 'Désactiver',
            }
          : undefined
      }
    >
      {active ? 'Désactiver' : 'Réactiver'}
    </ActionButton>
  )
}
