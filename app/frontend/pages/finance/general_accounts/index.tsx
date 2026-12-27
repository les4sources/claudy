// LE PLAN COMPTABLE : la liste numérotée des comptes. Rendu par
// `Finance::GeneralAccountsController#index`.
import { Head, Link } from '@inertiajs/react'
import { useState } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Code, Empty, PageHeader, Segmented, Status, Table, TextField, type Column, type Segment } from '../../../components/ui'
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
}

export type Props = { guide: GuideProps; classes: Segment[]; accounts: Account[]; urls: { new: string } }

export default function Index({ guide, classes, accounts, urls }: Props) {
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
          <Segmented label="Classe" items={classes} />
        </div>
        {accounts.length === 0 ? (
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
                columns={COLUMNS}
                rows={found}
                rowKey={(account) => account.id}
                empty={<Empty title="Aucun compte ne correspond">Essaie avec un autre mot, ou dans toutes les classes.</Empty>}
              />
            </section>
          </>
        )}
      </div>
    </>
  )
}

const COLUMNS: Column<Account>[] = [
  {
    key: 'name',
    label: 'Compte',
    render: (account) => (
      <>
        <Link className="ui-row-t" href={account.editUrl}>
          <span className="ui-bk-code">{account.code}</span> {account.name}
        </Link>
        {!account.active && <Status kind="off" label="Inactif" />}
      </>
    ),
  },
  { key: 'nature', label: 'Nature', render: (account) => account.natureLabel },
  { key: 'usage', label: 'Usage', render: (account) => [account.reconcilable && 'Lettrable', account.longTerm && 'Prêt à long terme'].filter(Boolean).join(' · ') || '—' },
]
