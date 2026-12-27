// LES COMPTES DE TRÉSORERIE : où l'argent se pose, et l'IBAN qui relie un
// relevé à son compte. Rendu par `Finance::CashAccountsController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Code, Empty, PageHeader, Status, Table, type Column } from '../../../components/ui'

type Account = {
  id: number
  name: string
  active: boolean
  entityName: string | null
  kindLabel: string
  generalAccount: string
  iban: string | null
  // Seul un compte en banque reçoit des relevés : les autres n'ont pas d'IBAN.
  editUrl: string | null
}

export type Props = { guide: GuideProps; accounts: Account[] }

export default function Index({ guide, accounts }: Props) {
  return (
    <>
      <Head title="Comptes de trésorerie" />
      <PageHeader dense title="Comptes de trésorerie" phrase="La banque, la caisse et Stripe. L’IBAN relie chaque relevé à son compte." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {accounts.length === 0 ? (
          <Empty title="Aucun compte de trésorerie">Les comptes de la banque, de la caisse et de Stripe apparaîtront ici.</Empty>
        ) : (
          <section className="ui-card ui-list-card" aria-label="Les comptes">
            <Table caption="Les comptes de trésorerie" columns={COLUMNS} rows={accounts} rowKey={(account) => account.id} />
          </section>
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
        <span className="ui-row-t">{account.name}</span>
        <span className="ui-bk-under">{[account.kindLabel, account.entityName].filter(Boolean).join(' · ')}</span>
        {!account.active && <Status kind="off" label="Inactif" />}
      </>
    ),
  },
  { key: 'general', label: 'Compte général', render: (account) => account.generalAccount },
  {
    key: 'iban',
    label: 'IBAN',
    render: (account) => {
      if (account.iban) return <Code>{account.iban}</Code>
      return account.editUrl ? <Status kind="todo" label="Pas d’IBAN" /> : '—'
    },
  },
  {
    key: 'actions',
    label: 'Actions',
    align: 'right',
    actions: true,
    render: (account) =>
      account.editUrl && (
        <Link className="ui-btn ui-btn-s" href={account.editUrl}>
          {account.iban ? 'Modifier l’IBAN' : 'Ajouter l’IBAN'}
        </Link>
      ),
  },
]
