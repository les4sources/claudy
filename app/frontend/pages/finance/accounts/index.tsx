// COMPTES COURANTS : qui doit quoi, du plus débiteur au plus créditeur.
// Rendu par `Finance::AccountsController#index` (`MemberAccounts::PageProps`).
import { Head, Link } from '@inertiajs/react'

import { Balance } from '../../../components/accounts/Balance'
import type { Account } from '../../../components/accounts/types'
import { AvatarStack, Button, Empty, PageHeader, Segmented, Status, Table, type AvatarPerson, type Segment } from '../../../components/ui'

export type Props = {
  accounts: (Account & { people: AvatarPerson[]; lastEntryOn: string | null })[]
  filters: Segment[]
  urls: { new: string; households: string }
}

export default function Index({ accounts, filters, urls }: Props) {
  const due = accounts.filter((account) => account.balanceCents > 0).length
  return (
    <>
      <Head title="Comptes courants" />
      <PageHeader
        title="Comptes courants"
        phrase={accounts.length === 0 ? undefined : due === 0 ? 'Tous les comptes sont à jour.' : `${due} compte${due > 1 ? 's ont' : ' a'} quelque chose à régler.`}
        actions={
          <>
            <Button icon="home" href={urls.households}>
              Ménages
            </Button>
            <Button variant="primary" icon="plus" href={urls.new}>
              Nouveau compte
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <Segmented label="Quels comptes" items={filters} />
        <section className="ui-card ui-list-card" aria-label="Les comptes">
          <Table
            caption="Les comptes courants"
            rows={accounts}
            rowKey={(account) => account.id}
            empty={<Empty title="Aucun compte ici">Crée un ménage puis son compte, ou le compte d’une entité (Semisto, Low tech…).</Empty>}
            columns={[
              {
                key: 'name',
                label: 'Compte',
                render: (account) => (
                  <span className="ui-acc-name">
                    <span className="ui-acc-who">
                      <AvatarStack people={account.people} />
                    </span>
                    <span>
                      <Link className="ui-row-t" href={account.url}>
                        {account.name}
                      </Link>
                      <small className="ui-xp-sub">{account.anchor}</small>
                      {!account.active && <Status kind="off" label="Inactif" />}
                    </span>
                  </span>
                ),
              },
              { key: 'last', label: 'Dernière écriture', render: (account) => account.lastEntryOn ?? 'Aucune' },
              { key: 'balance', label: 'Solde', align: 'right', mobile: 'aside', render: (account) => <Balance cents={account.balanceCents} /> },
            ]}
          />
        </section>
      </div>
    </>
  )
}
