import { Link } from '@inertiajs/react'
import { useState } from 'react'

import { sendVisit } from '../../utils/visits'
import { Button, Money, Table } from '../ui'

export type Candidate = { id: number; name: string; code: string; balanceCents: number; barMissing: boolean; url: string }

// À ÉMETTRE : tous les comptes au solde non nul sont cochés d'office. Tant que
// le mois n'est pas fini, la liste se lit mais rien ne s'émet : le bar et les
// charges du dernier jour manqueraient.
export function IssueCard({ candidates, monthName, opensOn, url }: { candidates: Candidate[]; monthName: string; opensOn: string | null; url: string }) {
  const [chosen, setChosen] = useState(() => new Set(candidates.map(({ id }) => id)))
  const [busy, setBusy] = useState(false)
  const count = chosen.size
  const toggle = (id: number) =>
    setChosen((before) => {
      const after = new Set(before)
      if (!after.delete(id)) after.add(id)
      return after
    })

  const issue = async () => {
    if (busy) return
    setBusy(true)
    try {
      await sendVisit('post', url, { member_account_ids: [...chosen] })
    } catch {
      // Un compte refusé : `Flash` dit lequel et pourquoi, il reste ici.
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="ui-card ui-ma-card" aria-labelledby="a-emettre">
      <header className="ui-ma-h">
        <div>
          <h2 id="a-emettre">À émettre</h2>
          <p>
            {opensOn
              ? `Les décomptes s’émettent à partir du ${opensOn}, une fois la feuille de bar et les charges du mois posées.`
              : 'L’émission fige les montants et verrouille les écritures du mois. Une ligne arrivée après l’envoi passe sur le décompte suivant.'}
          </p>
        </div>
        {!opensOn && (
          <Button variant="primary" loading={busy} disabled={count === 0} onClick={issue}>
            {`Émettre ${count} décompte${count > 1 ? 's' : ''}`}
          </Button>
        )}
      </header>
      <div className="ui-list-card">
        <Table
          caption={`Les comptes sans décompte pour ${monthName}`}
          rows={candidates}
          rowKey={(account) => account.id}
          columns={[
            {
              key: 'account',
              label: 'Compte',
              render: (account) => (
                <div className="ui-ds-pick">
                  {!opensOn && (
                    <label className="ui-checkbox">
                      <input type="checkbox" aria-label={`Émettre pour ${account.name}`} checked={chosen.has(account.id)} onChange={() => toggle(account.id)} />
                    </label>
                  )}
                  <div>
                    <Link className="ui-row-t" href={account.url}>
                      {account.name}
                    </Link>
                    <small className="ui-xp-sub">{account.code}</small>
                    {account.barMissing && <small className="ui-ds-gap">Aucune ligne de bar ce mois-ci : la feuille de bar est-elle saisie ?</small>}
                  </div>
                </div>
              ),
            },
            { key: 'balance', label: 'Solde actuel', align: 'right', mobile: 'aside', render: (account) => <Money cents={account.balanceCents} strong /> },
          ]}
        />
      </div>
    </section>
  )
}
