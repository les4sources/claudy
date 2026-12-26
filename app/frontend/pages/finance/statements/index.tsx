// DÉCOMPTES d'un mois : à qui en émettre un, et ceux qui sont émis (envoyer,
// relancer, régler). Rien ne part tout seul. Rendu par
// `Finance::StatementsController#index` (`AccountStatements::PageProps`).
import { Head, Link, router } from '@inertiajs/react'
import { useState } from 'react'

import { IssueCard, type Candidate } from '../../../components/accounts/IssueCard'
import { StatementActions } from '../../../components/accounts/StatementActions'
import type { Statement } from '../../../components/accounts/statements'
import { CheckboxField, Empty, Money, PageHeader, SearchableSelect, Status, Table, type SelectOption } from '../../../components/ui'

export type Props = {
  month: string
  monthName: string
  // Le jour où l'émission s'ouvre, tant que le mois n'est pas fini.
  opensOn: string | null
  months: SelectOption[]
  includeZero: boolean
  candidates: Candidate[]
  statements: Statement[]
  urls: { index: string; issue: string }
}

export default function Index({ month, monthName, opensOn, months, includeZero, candidates, statements, urls }: Props) {
  const [chosen, setChosen] = useState(month)
  const show = (change: { month?: string; zero?: boolean }) => {
    const zero = change.zero ?? includeZero
    if (change.month) setChosen(change.month)
    router.get(urls.index, { month: change.month ?? month, ...(zero && { include_zero: '1' }) }, { preserveScroll: true })
  }
  const toSend = statements.filter((statement) => !statement.sent && !statement.settled).length

  return (
    <>
      <Head title={`Décomptes de ${monthName}`} />
      <PageHeader title={`Décomptes de ${monthName}`} phrase={phrase(candidates.length, toSend, opensOn)} />
      <div className="ui-stack">
        <div className="ui-ds-bar">
          <SearchableSelect label="Mois" options={months} value={chosen} placeholder="Chercher un mois…" onChange={(value) => show({ month: value })} />
          <CheckboxField label="Inclure les soldes nuls" checked={includeZero} onChange={(event) => show({ zero: event.target.checked })} />
        </div>
        {candidates.length > 0 && (
          // Un autre mois, ou un compte de moins : la sélection repart entière.
          <IssueCard key={`${month}-${candidates.map(({ id }) => id).join('-')}`} candidates={candidates} monthName={monthName} opensOn={opensOn} url={urls.issue} />
        )}
        <section className="ui-card ui-ma-card" aria-labelledby="emis">
          <header className="ui-ma-h">
            <div>
              <h2 id="emis">Décomptes émis</h2>
              {statements.length > 0 && <p>Un décompte jamais envoyé peut se régénérer ou s’annuler. Une fois envoyé, il ne bouge plus.</p>}
            </div>
          </header>
          <div className="ui-list-card">
            <Table
              caption={`Les décomptes émis pour ${monthName}`}
              rows={statements}
              rowKey={(statement) => statement.id}
              empty={<Empty title="Aucun décompte émis">Ceux de {monthName} s’afficheront ici.</Empty>}
              columns={[
                {
                  key: 'account',
                  label: 'Compte',
                  render: (statement) => (
                    <>
                      <Link className="ui-row-t" href={statement.accountUrl}>
                        {statement.account}
                      </Link>
                      <small className="ui-xp-sub">{statement.code}</small>
                      <div>
                        <Status kind={statement.status.kind} label={statement.status.label} />
                      </div>
                      {statement.reminders > 0 && (
                        <small className="ui-xp-sub">
                          {statement.reminders} relance{statement.reminders > 1 ? 's' : ''}
                        </small>
                      )}
                    </>
                  ),
                },
                { key: 'opening', label: 'Ouverture', align: 'right', render: (statement) => <Money cents={statement.openingCents} /> },
                { key: 'moves', label: 'Mouvements', align: 'right', render: (statement) => <Money cents={statement.movesCents} /> },
                {
                  key: 'closing',
                  label: 'Total dû',
                  align: 'right',
                  mobile: 'aside',
                  render: (statement) => (
                    <>
                      <Money cents={statement.closingCents} strong />
                      {statement.ledgerCents !== null && (
                        <small className="ui-ds-gap">
                          Grand livre : <Money cents={statement.ledgerCents} />
                          <br />
                          {statement.regenerable ? 'à régénérer' : 'l’écart passera sur le décompte suivant'}
                        </small>
                      )}
                    </>
                  ),
                },
                { key: 'actions', label: 'Gestes', align: 'right', actions: true, render: (statement) => <StatementActions statement={statement} /> },
              ]}
            />
          </div>
        </section>
      </div>
    </>
  )
}

const phrase = (toIssue: number, toSend: number, opensOn: string | null) => {
  if (opensOn) return `Le mois n’est pas terminé : l’émission s’ouvre le ${opensOn}.`
  const parts = [toIssue > 0 && `${toIssue} à émettre`, toSend > 0 && `${toSend} à envoyer`].filter(Boolean)
  return parts.length > 0 ? `${parts.join(', ')}.` : undefined
}
