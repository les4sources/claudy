// UN COMPTE : son année mois par mois, ce qui reste à régler, son grand livre.
// Rendu par `Finance::AccountsController#show`, `#poste` et `#mois` : le détail
// d'un poste ou d'un mois est la même page, sa fenêtre ouverte.
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import { DetailDialog } from '../../../components/accounts/DetailDialog'
import { EntryFormDialog, SettlementDialog } from '../../../components/accounts/EntryDialogs'
import { Ledger } from '../../../components/accounts/Ledger'
import { OutstandingCard } from '../../../components/accounts/OutstandingCard'
import type { Account, AccountDetail, EntryChoices, LedgerGroup, Outstanding, Strip } from '../../../components/accounts/types'
import { YearStrip } from '../../../components/accounts/YearStrip'
import { Button, Code, Money, PageHeader, Status } from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'

export type Props = {
  account: Account & { openingBalanceCents: number; openingBalanceOn: string | null }
  strip: Strip
  outstanding: Outstanding
  ledger: LedgerGroup[]
  detail: AccountDetail | null
  choices: EntryChoices
  today: string
  urls: { index: string; show: string; reading: string; edit: string; settlements: string; entries: string }
}

export default function Show({ account, strip, outstanding, ledger, detail, choices, today, urls }: Props) {
  const [adding, setAdding] = useState<'settlement' | 'entry' | null>(null)
  // L'adresse suit la fenêtre ouverte : elle se partage et se recharge.
  const openDetail = (url: string) => router.get(url, {}, { ...keep, only: ['detail'] })
  const closeDetail = () => router.get(urls.show, { annee: strip.year }, { ...keep, only: ['detail'], replace: true })
  const form = { onClose: () => setAdding(null), today, choices }

  return (
    <>
      <Head title={account.name} />
      <PageHeader
        crumbs={[{ label: 'Comptes courants', href: urls.index }, { label: account.name }]}
        title={account.name}
        phrase={<BalancePhrase cents={account.balanceCents} />}
        intro={
          <p className="ui-ma-id">
            <Code>{account.code}</Code> {account.anchor}
            {!account.active && <Status kind="off" label="Inactif" />}
          </p>
        }
        actions={
          <>
            <Button icon="chart" href={urls.reading}>
              Lecture du compte
            </Button>
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
            <Button variant="primary" icon="wallet" onClick={() => setAdding('settlement')}>
              Enregistrer un règlement
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <YearStrip strip={strip} onOpen={openDetail} />
        {(outstanding.totalCents > 0 || account.balanceCents >= 0) && (
          <OutstandingCard outstanding={outstanding} code={account.code} onOpen={openDetail} />
        )}
        {account.balanceCents < 0 && (
          <section className="ui-card ui-ma-card is-credit" aria-label="En sa faveur">
            <header className="ui-ma-h">
              <div>
                <h2>En sa faveur</h2>
                <p>
                  {account.kind === 'human'
                    ? `Les 4 Sources doit cette somme à ${account.name} : elle se règle par virement.`
                    : 'Ce compte est créditeur : Les 4 Sources lui doit cette somme.'}
                </p>
              </div>
              <span className="ui-ma-total">
                <Money cents={-account.balanceCents} strong />
              </span>
            </header>
          </section>
        )}
        <section className="ui-card ui-ma-card" aria-labelledby="grand-livre">
          <header className="ui-ma-h">
            <div>
              <h2 id="grand-livre">Grand livre</h2>
              <p>
                Solde d’ouverture{account.openingBalanceOn && ` au ${account.openingBalanceOn}`} : {formatCents(account.openingBalanceCents)}
              </p>
            </div>
            <Button icon="plus" onClick={() => setAdding('entry')}>
              Ajouter une écriture
            </Button>
          </header>
          <div className="ui-list-card">
            <Ledger groups={ledger} />
          </div>
        </section>
      </div>
      <DetailDialog detail={detail} account={account.name} onClose={closeDetail} />
      <SettlementDialog {...form} open={adding === 'settlement'} url={urls.settlements} code={account.code} />
      <EntryFormDialog {...form} open={adding === 'entry'} url={urls.entries} />
    </>
  )
}

function BalancePhrase({ cents }: { cents: number }) {
  if (cents === 0) return <>Le compte est à jour.</>
  return (
    <>
      Solde : <b>{formatCents(Math.abs(cents))}</b> {cents > 0 ? 'à régler' : 'en sa faveur'}.
    </>
  )
}
