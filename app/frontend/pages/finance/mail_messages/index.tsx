// BOITE DE RÉCEPTION : les mails arrivés sur compta@, avec ce que Claudy y a
// reconnu. On y vient pour vider la file. Rendu par
// `Finance::MailMessagesController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Badge, Empty, FilterBar, PageHeader, SearchFilter, Segmented, Status, Table, type Column, type Segment } from '../../../components/ui'

type Mail = {
  id: number
  received: string
  sender: string
  address: string | null
  subject: string
  nature: string | null
  url: string
  pieces: { id: number; summary: string; invoiceUrl: string | null }[]
}

export type Props = {
  guide: GuideProps
  accounts: { address: string; read: string; problem: string | null }[]
  status: string
  query: string
  tabs: Segment[]
  messages: Mail[]
  urls: { sync: string }
}

export default function Index({ guide, accounts, status, query, tabs, messages, urls }: Props) {
  return (
    <>
      <Head title="Boite de réception" />
      <PageHeader
        dense
        title="Boite de réception"
        phrase="Chaque mail sort de la file par une facture enregistrée, ou parce que tu l’ignores."
        actions={<ActionButton href={urls.sync}>Relever maintenant</ActionButton>}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-hint">
          {accounts.length === 0 && 'Aucune boite déclarée pour la compta.'}
          {accounts.map((account) => (
            <div key={account.address}>
              <strong>{account.address}</strong> · {account.read} {account.problem && <Status kind="no" label={account.problem} />}
            </div>
          ))}
        </div>
        <FilterBar>
          <Segmented label="Où en sont les mails" items={tabs} />
          <SearchFilter value={query} label="Chercher un mail" placeholder="Expéditeur, adresse, sujet…" />
        </FilterBar>
        <section className="ui-card ui-list-card" aria-label="Les mails">
          <Table caption="Les mails" rows={messages} rowKey={(mail) => mail.id} columns={COLUMNS} empty={<Nothing status={status} query={query} />} />
        </section>
      </div>
    </>
  )
}

function Nothing({ status, query }: { status: string; query: string }) {
  if (query) return <Empty>Aucun mail ne correspond à « {query} » ici.</Empty>
  if (status !== 'pending') return <Empty>Rien ici.</Empty>
  return <Empty title="La file est vide">Chaque facture reçue sur la boite compta apparaîtra ici, avec ce que Claudy a déjà reconnu.</Empty>
}

const COLUMNS: Column<Mail>[] = [
  {
    key: 'subject',
    label: 'Sujet',
    render: (mail) => (
      <>
        <Link className="ui-row-t" href={mail.url}>
          {mail.subject}
        </Link>{' '}
        {mail.nature && <Badge>{mail.nature}</Badge>}
      </>
    ),
  },
  {
    key: 'sender',
    label: 'Expéditeur',
    render: (mail) => (
      <>
        {mail.sender}
        {mail.address && <small className="ui-xp-sub">{mail.address}</small>}
      </>
    ),
  },
  { key: 'received', label: 'Reçu', render: (mail) => mail.received },
  {
    key: 'pieces',
    label: 'Pièces',
    render: (mail) =>
      mail.pieces.length === 0
        ? 'Aucune pièce jointe'
        : mail.pieces.map((piece) => (
            <div key={piece.id}>
              {piece.invoiceUrl ? (
                <a href={piece.invoiceUrl}>
                  <Status kind="ok" label={piece.summary} />
                </a>
              ) : (
                piece.summary
              )}
            </div>
          )),
  },
]
