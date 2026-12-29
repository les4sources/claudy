// STRIPE : où en est chaque compte, et où va chaque catégorie de ventes. Rendu
// par `Finance::StripeController#index`.
import { Head, Link } from '@inertiajs/react'
import { useState } from 'react'

import { Amount } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, ChoiceField, Empty, Notice, PageHeader, Stat, Stats, Table, type Column, type SelectOption } from '../../../components/ui'

type Mapping = {
  id: number
  category: string
  generalAccount: string
  teamName: string | null
  entityName: string | null
  urls: { edit: string; remove: string }
}
type Account = {
  id: number
  name: string
  mode: string
  modeLabel: string
  accountKey: string | null
  entityName: string | null
  // En mode grand livre, l'affectation se décide une fois par catégorie.
  ledger: boolean
  payoutsCount: number
  transactionsCount: number
  pendingCount: number
  lastImportOn: string | null
  mappings: Mapping[]
  uncovered: { label: string; count: number; grossCents: number; detail: string; newUrl: string }[]
  urls: { mode: string; pending: string; newMapping: string }
}

export type Props = { guide: GuideProps; accounts: Account[]; modes: SelectOption[]; urls: { queue: string; cost: string } }

export default function Index({ guide, accounts, modes, urls }: Props) {
  return (
    <>
      <Head title="Stripe" />
      <PageHeader
        dense
        title="Stripe"
        phrase="Les paiements par carte, et le compte où va chaque catégorie de ventes."
        actions={
          <>
            <Button href={urls.queue}>À affecter</Button>
            <Button href={urls.cost}>Coût d’encaissement</Button>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {accounts.length === 0 ? (
          <Empty title="Aucun compte Stripe">Il apparaîtra ici dès qu’un compte de trésorerie Stripe existera.</Empty>
        ) : (
          accounts.map((account) => <StripeAccount key={account.id} account={account} modes={modes} />)
        )}
      </div>
    </>
  )
}

function StripeAccount({ account, modes }: { account: Account; modes: SelectOption[] }) {
  return (
    <Card title={account.name} sub={[account.modeLabel, account.entityName, account.accountKey].filter(Boolean).join(' · ')}>
      <div className="ui-stack">
        <Stats label={`Les chiffres de ${account.name}`}>
          <Stat label="Versements" value={account.payoutsCount} />
          <Stat label="Transactions" value={account.transactionsCount} />
          <Stat
            label="Lignes en attente"
            value={account.pendingCount}
            href={account.pendingCount > 0 ? account.urls.pending : undefined}
            sub={account.pendingCount > 0 ? 'Les voir dans « À affecter »' : undefined}
          />
          <Stat label="Dernier import" value={account.lastImportOn ?? '—'} />
        </Stats>
        {account.ledger && <Mappings account={account} />}
        <ModeChoice key={account.mode} account={account} modes={modes} />
      </div>
    </Card>
  )
}

function Mappings({ account }: { account: Account }) {
  return (
    <section className="ui-stack" aria-label="Correspondances par catégorie">
      {account.uncovered.length > 0 && (
        <Notice tone="todo" title={account.uncovered.length === 1 ? '1 catégorie sans correspondance' : `${account.uncovered.length} catégories sans correspondance`}>
          <p>Leurs recettes restent dans « À affecter » tant que personne n’a dit où elles vont.</p>
          <ul className="ui-bk-allocs">
            {account.uncovered.map((row) => (
              <li key={row.label}>
                <span>
                  <strong>{row.label}</strong> : {row.count === 1 ? '1 transaction' : `${row.count} transactions`}, <Amount cents={row.grossCents} detail={row.detail} />
                </span>
                <Link href={row.newUrl}>Créer la correspondance</Link>
              </li>
            ))}
          </ul>
        </Notice>
      )}
      {account.mappings.length === 0 ? (
        <Empty title="Aucune correspondance">Toutes les recettes de ce compte restent en attente dans « À affecter ».</Empty>
      ) : (
        <Table caption={`Les correspondances de ${account.name}`} columns={MAPPINGS} rows={account.mappings} rowKey={(mapping) => mapping.id} />
      )}
      <div className="ui-bk-gestures ui-bk-start">
        <Link className="ui-btn" href={account.urls.newMapping}>
          Ajouter une correspondance
        </Link>
      </div>
    </section>
  )
}

// Changer de mode change la façon dont TOUT ce compte entre en comptabilité :
// la fenêtre le dit avant, pas après.
function ModeChoice({ account, modes }: { account: Account; modes: SelectOption[] }) {
  const [mode, setMode] = useState(account.mode)
  return (
    <div className="ui-bk-inline">
      <ChoiceField label="Comment ce compte entre en comptabilité" options={modes} value={mode} onChange={setMode} />
      {mode !== account.mode && (
        <ActionButton
          method="patch"
          href={account.urls.mode}
          data={{ stripe_mode: mode }}
          confirm={{
            title: `Changer le mode de « ${account.name} » ?`,
            text: 'Toutes ses prochaines opérations entreront en comptabilité autrement. Une fois des transactions importées en mode grand livre, on ne revient plus au mode par versement.',
            confirmLabel: 'Changer le mode',
          }}
        >
          Changer le mode
        </ActionButton>
      )}
    </div>
  )
}

const MAPPINGS: Column<Mapping>[] = [
  {
    key: 'category',
    label: 'Catégorie',
    render: (mapping) => (
      <Link className="ui-row-t" href={mapping.urls.edit}>
        {mapping.category}
      </Link>
    ),
  },
  { key: 'account', label: 'Compte général', render: (mapping) => mapping.generalAccount },
  { key: 'team', label: 'Pôle', render: (mapping) => mapping.teamName ?? 'Sans pôle' },
  { key: 'entity', label: 'Structure', render: (mapping) => mapping.entityName ?? 'Celle du compte' },
  {
    key: 'actions',
    label: 'Actions',
    align: 'right',
    actions: true,
    render: (mapping) => (
      <ActionButton
        small
        variant="ghost"
        method="delete"
        href={mapping.urls.remove}
        confirm={{ title: `Retirer la correspondance « ${mapping.category} » ?`, text: 'Les lignes déjà affectées gardent la leur. Les prochaines attendront dans « À affecter ».', confirmLabel: 'Retirer', danger: true }}
      >
        Retirer
      </ActionButton>
    ),
  },
]
