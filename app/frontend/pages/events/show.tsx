// La fiche d'un événement : ses informations, les visites de sa page web et sa
// discussion ; à côté, sa comptabilité. Rendu par `EventsController#show`
// (`Settings::EventProps`).
import { Head } from '@inertiajs/react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import { EventAccounts, type EventAccountsProps } from '../../components/events/EventAccounts'
import { WebPageCard, type WebPage, type WebPageVisits } from '../../components/events/WebPageCard'
import { ActionButton, Button, Card, Dot, Facts, Money, PageHeader, RichTextView, Status, Tabs, type StatusKind } from '../../components/ui'
import type { EventCategory } from './index'

type Info = {
  startsOn: string
  endsOn: string
  signupUrl: string | null
  attendees: number | null
  salesCents: number | null
  location: string | null
  notesHtml: string | null
  webPage: WebPage | null
  thread: ThreadProps
}

export type Props = {
  event: { name: string; moment: string; status: { kind: StatusKind; label: string }; category: EventCategory | null }
  // L'un ou l'autre, selon l'onglet.
  info: Info | null
  accounts: EventAccountsProps | null
  // Vient après la page, quand l'événement a sa page web.
  visits?: WebPageVisits
  urls: { index: string; information: string; accounts: string; edit: string; duplicate: string; destroy: string; agenda: string }
}

export default function Show({ event, info, accounts, visits, urls }: Props) {
  return (
    <>
      <Head title={event.name} />
      <PageHeader
        crumbs={[{ label: 'Événements', href: urls.index }, { label: event.name }]}
        title={event.name}
        phrase={event.moment}
        tags={
          <>
            <Status {...event.status} />
            {event.category && (
              <a className="ui-ev-cat" href={event.category.url}>
                <Dot color={event.category.color} />
                {event.category.name}
              </a>
            )}
          </>
        }
        actions={
          <>
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
            <Button icon="copy" href={urls.duplicate}>
              Dupliquer
            </Button>
            <Button variant="ghost" icon="calendar" href={urls.agenda}>
              Agenda
            </Button>
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.destroy}
              method="delete"
              confirm={{ title: `Supprimer « ${event.name} » ?`, confirmLabel: 'Supprimer l’événement', danger: true }}
            >
              Supprimer
            </ActionButton>
          </>
        }
      />
      <Tabs
        label="Parties de l’événement"
        items={[
          { label: 'Informations', href: urls.information, current: !accounts },
          { label: 'Comptabilité', href: urls.accounts, current: Boolean(accounts) },
        ]}
      />
      {accounts && <EventAccounts accounts={accounts} />}
      {info && <Information info={info} visits={visits} editUrl={urls.edit} />}
    </>
  )
}

function Information({ info, visits, editUrl }: { info: Info; visits?: WebPageVisits; editUrl: string }) {
  return (
    <div className="ui-set-split">
      <div className="ui-stack">
        <Card title="Informations">
          <Facts
            items={[
              { label: 'Début', value: info.startsOn },
              { label: 'Fin', value: info.endsOn },
              { label: 'Lieu', value: info.location },
              { label: 'Inscription', value: info.signupUrl && <Outside url={info.signupUrl} /> },
              { label: 'Participants', value: info.attendees },
              { label: 'Ventes', value: info.salesCents !== null && info.salesCents !== undefined ? <Money cents={info.salesCents} /> : null },
            ]}
          />
        </Card>
        {info.notesHtml && (
          <Card title="Notes internes">
            <RichTextView html={info.notesHtml} />
          </Card>
        )}
        <CommentThread thread={info.thread} title="Discussion sur l’événement" />
      </div>
      <div className="ui-stack">
        <WebPageCard page={info.webPage} visits={visits} editUrl={editUrl} />
      </div>
    </div>
  )
}

function Outside({ url }: { url: string }) {
  return (
    <a href={url} target="_blank" rel="noopener">
      {url.replace(/^https?:\/\/(www\.)?/, '')}
    </a>
  )
}
