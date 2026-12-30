// BATCH COOKING : les sessions, et ce qui est dû aux cuisiniers. Rendu par
// `Finance::BatchCookingSessionsController#index` (`BatchCooking::PageProps`).
import { Head, Link } from '@inertiajs/react'
import { Suspense, lazy, useEffect, useState } from 'react'

import { ActionButton, Avatar, Button, Code, Empty, Money, PageHeader, Status, Table, type AvatarPerson } from '../../../components/ui'
import { alreadySeen, markSeen } from '../../../components/accounts/banquet/seen'

const Banquet = lazy(() => import('../../../components/accounts/banquet/Banquet'))

type Session = {
  id: number
  date: string
  notes: string | null
  meals: number
  portions: number
  households: number
  // La plus grande part d'abord.
  cooks: AvatarPerson[]
  billedCents: number
  dueCents: number
  editUrl: string
  url: string
}

type Payable = {
  id: number
  name: string
  url: string
  iban: string | null
  holder: string | null
  fillUrl: string | null
  communication: string
  dueCents: number
}

// Juste après une nouvelle session : ceux qu'on remercie, et ceux qui ont mangé.
type Thanks = { sessionId: number; cooks: AvatarPerson[]; guests: AvatarPerson[] }

export type Props = {
  sessions: Session[]
  payables: Payable[]
  payablesCents: number
  thanks?: Thanks | null
  urls: { new: string; unallocated: string }
}

export default function Index({ sessions, payables, payablesCents, thanks, urls }: Props) {
  const [party, setParty] = useState(() => (thanks && !alreadySeen(thanks.sessionId) ? thanks : null))
  useEffect(() => {
    if (party) markSeen(party.sessionId)
  }, [party])

  return (
    <>
      {party && (
        <Suspense fallback={null}>
          <Banquet cooks={party.cooks} guests={party.guests} onClose={() => setParty(null)} />
        </Suspense>
      )}
      <Head title="Batch cooking" />
      <PageHeader
        title="Batch cooking"
        phrase={payables.length > 0 ? <PayablePhrase count={payables.length} cents={payablesCents} /> : undefined}
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouvelle session
          </Button>
        }
      />
      <div className="ui-stack">
        {payables.length > 0 && (
          <section className="ui-card ui-ma-card" aria-labelledby="a-payer">
            <header className="ui-ma-h">
              <div>
                <h2 id="a-payer">Cuisiniers à payer</h2>
                <p>
                  Le virement se rapproche ensuite depuis <a href={urls.unallocated}>À affecter</a> : une ligne sortante du bon montant, ou au bon IBAN,
                  propose de solder le compte.
                </p>
              </div>
            </header>
            <div className="ui-list-card">
              <Table
                caption="Les cuisiniers à payer"
                rows={payables}
                rowKey={(payable) => payable.id}
                columns={[
                  {
                    key: 'name',
                    label: 'Cuisinier',
                    render: (payable) => (
                      <Link className="ui-row-t" href={payable.url}>
                        {payable.name}
                      </Link>
                    ),
                  },
                  { key: 'iban', label: 'IBAN', render: (payable) => <Iban payable={payable} /> },
                  { key: 'communication', label: 'Communication', render: (payable) => <Code>{payable.communication}</Code> },
                  { key: 'due', label: 'Dû', align: 'right', mobile: 'aside', render: (payable) => <Money cents={payable.dueCents} strong /> },
                ]}
              />
            </div>
          </section>
        )}
        <section className="ui-card ui-list-card" aria-label="Les sessions">
          <Table
            caption="Les sessions de batch cooking"
            rows={sessions}
            rowKey={(session) => session.id}
            empty={
              <Empty title="Aucune session">Une session, c’est ce qu’on a cuisiné un jour donné : les personnes servies par famille, et qui était en cuisine.</Empty>
            }
            columns={[
              {
                key: 'date',
                label: 'Date',
                render: (session) => (
                  <>
                    <Link className="ui-row-t" href={session.editUrl}>
                      {session.date}
                    </Link>
                    {session.notes && <small className="ui-xp-sub">{session.notes}</small>}
                  </>
                ),
              },
              { key: 'cooks', label: 'Cuisiniers', mobile: 'bare', render: (session) => <Cooks people={session.cooks} /> },
              { key: 'meals', label: 'Repas', align: 'right', render: (session) => session.meals },
              { key: 'portions', label: 'Portions', align: 'right', render: (session) => session.portions },
              { key: 'households', label: 'Familles', align: 'right', render: (session) => session.households },
              { key: 'billed', label: 'Facturé', align: 'right', mobile: 'aside', render: (session) => <Money cents={session.billedCents} /> },
              { key: 'due', label: 'Dû aux cuisiniers', align: 'right', render: (session) => <Money cents={session.dueCents} /> },
              {
                key: 'delete',
                label: 'Supprimer',
                align: 'right',
                actions: true,
                render: (session) => (
                  <ActionButton
                    icon="trash"
                    iconOnly
                    small
                    href={session.url}
                    method="delete"
                    confirm={{ title: `Supprimer la session du ${session.date} ?`, text: 'Ses écritures quittent les comptes avec elle.', confirmLabel: 'Supprimer', danger: true }}
                  >
                    Supprimer cette session
                  </ActionButton>
                ),
              },
            ]}
          />
        </section>
      </div>
    </>
  )
}

// Les cuisiniers en avant (Michael, 2026-12-30) : leur photo et leur nom.
function Cooks({ people }: { people: AvatarPerson[] }) {
  if (people.length === 0) return null
  return (
    <span className="ui-who-list">
      {people.map((person) => (
        <span key={person.name} className="ui-who">
          <Avatar person={person} />
          {person.name}
        </span>
      ))}
    </span>
  )
}

function PayablePhrase({ count, cents }: { count: number; cents: number }) {
  return (
    <>
      <Money cents={cents} strong /> à verser à {count} cuisinier{count > 1 ? 's' : ''}.
    </>
  )
}

function Iban({ payable }: { payable: Payable }) {
  if (payable.iban) {
    return (
      <>
        <Code>{payable.iban}</Code>
        {payable.holder && <small className="ui-xp-sub">Titulaire : {payable.holder}</small>}
      </>
    )
  }
  return (
    <>
      <Status kind="todo" label="IBAN manquant" />{' '}
      {payable.fillUrl && (
        <a className="ui-card-link" href={payable.fillUrl}>
          Renseigner
        </a>
      )}
    </>
  )
}
