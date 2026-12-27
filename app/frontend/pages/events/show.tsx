// La fiche d'un événement : ses informations, sa place sur le site et sa
// discussion ; à côté, sa comptabilité. Rendu par `EventsController#show`
// (`Settings::EventProps`).
import { Head } from '@inertiajs/react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import { EventAccounts, type EventAccountsProps } from '../../components/events/EventAccounts'
import { PublicationCard, type Publication } from '../../components/site/PublicationCard'
import { ActionButton, Button, Card, Dot, Empty, Facts, Money, PageHeader, RichTextView, Status, Tabs, type StatusKind } from '../../components/ui'
import type { EventCategory } from './index'

type Info = {
  startsOn: string
  endsOn: string
  signupUrl: string | null
  attendees: number | null
  salesCents: number | null
  imageUrl: string | null
  notesHtml: string | null
  public: { location: string | null; price: string | null; summary: string | null; descriptionHtml: string | null; videoUrl: string | null }
  site: Publication
  thread: ThreadProps
}

export type Props = {
  event: { name: string; moment: string; status: { kind: StatusKind; label: string }; category: EventCategory | null }
  // L'un ou l'autre, selon l'onglet.
  info: Info | null
  accounts: EventAccountsProps | null
  urls: { index: string; information: string; accounts: string; edit: string; duplicate: string; destroy: string; agenda: string }
}

export default function Show({ event, info, accounts, urls }: Props) {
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
              confirm={{ title: `Supprimer « ${event.name} » ?`, text: info?.site.url ? 'Il disparaît aussi du site.' : undefined, confirmLabel: 'Supprimer l’événement', danger: true }}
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
      {info && <Information info={info} />}
    </>
  )
}

function Information({ info }: { info: Info }) {
  const { location, price, summary, descriptionHtml, videoUrl } = info.public
  return (
    <div className="ui-set-split">
      <div className="ui-stack">
        <Card title="Informations">
          <Facts
            items={[
              { label: 'Début', value: info.startsOn },
              { label: 'Fin', value: info.endsOn },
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
        <Card title="Ce que lit le public">
          {summary || descriptionHtml || location || price || videoUrl ? (
            <>
              <Facts
                items={[
                  { label: 'Résumé', value: summary },
                  { label: 'Lieu', value: location },
                  { label: 'Prix', value: price },
                  { label: 'Vidéo', value: videoUrl && <Outside url={videoUrl} /> },
                ]}
              />
              {descriptionHtml && (
                <div className="ui-set-after">
                  <RichTextView html={descriptionHtml} />
                </div>
              )}
            </>
          ) : (
            <Empty>Rien d’écrit pour le site.</Empty>
          )}
        </Card>
        <CommentThread thread={info.thread} title="Discussion sur l’événement" />
      </div>
      <div className="ui-stack">
        <PublicationCard publication={info.site} words={{ online: 'Publié', hidden: 'Cet événement n’est pas visible sur le site.', remove: 'Retirer cet événement du site ?' }}>
          {!info.site.url && (!summary || !descriptionHtml) && <p className="ui-warn-t">Écris le résumé et la description avant de publier.</p>}
        </PublicationCard>
        {info.imageUrl && <img className="ui-set-photo" src={info.imageUrl} alt="" />}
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
