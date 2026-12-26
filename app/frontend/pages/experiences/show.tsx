// La fiche d'une activité : ce qu'elle est, sa place sur le site, ses
// prochaines réservations et la grille de ses créneaux.
// Rendu par `ExperiencesController#show` (`Experiences::ShowProps`).
import { Head } from '@inertiajs/react'

import { MonthNav } from '../../components/experiences/months'
import { SlotGrid, type SlotCalendar } from '../../components/experiences/SlotGrid'
import { ActionButton, Avatar, Badge, Button, Card, Empty, Facts, Money, PageHeader, RichTextView, Row, Rows, Status, type AvatarPerson, type StatusKind } from '../../components/ui'

export type Props = {
  name: string
  photoUrl: string | null
  price: string | null
  participants: string
  duration: string | null
  team: string | null
  pay: { hourlyCents: number; ownRate: boolean; feeCents: number | null; hours: string | null }
  summary: string | null
  descriptionHtml: string | null
  site: {
    publishedOn: string | null
    path: string
    url: string | null
    visits: { recent: number; days: number; total: number; since: string; clicks: number; submissions: number } | null
    statsUrl: string | null
    publishUrl: string | null
    unpublishUrl: string | null
  }
  bookings: { id: number; date: string; time: string; participants: number; client: string | null; url: string; status: { kind: StatusKind; label: string } }[]
  carriers: (AvatarPerson & { summary: string | null })[]
  // `blockHours` absent : sans durée en heures, pas de grille.
  calendar: SlotCalendar & { blockHours: string | null }
  canEdit: boolean
  urls: { index: string; edit: string; destroy: string }
}

const plural = (count: number, word: string) => `${count} ${word}${count > 1 ? 's' : ''}`

export default function Show(props: Props) {
  const { name, photoUrl, price, participants, duration, team, pay, summary, descriptionHtml, site, bookings, carriers, calendar, canEdit, urls } = props
  return (
    <>
      <Head title={name} />
      <PageHeader
        crumbs={[{ label: 'Activités', href: urls.index }, { label: name }]}
        title={name}
        phrase={summary}
        actions={
          canEdit && (
            <>
              <Button icon="pencil" href={urls.edit}>
                Modifier
              </Button>
              <ActionButton
                variant="ghost"
                icon="trash"
                href={urls.destroy}
                method="delete"
                confirm={{ title: 'Supprimer cette activité ?', text: 'Elle disparaît de la liste et ne pourra plus être réservée. Son historique est gardé.', confirmLabel: 'Supprimer l’activité', danger: true }}
              >
                Supprimer
              </ActionButton>
            </>
          )
        }
      />
      <div className="ui-xp-cols">
        <div className="ui-stack">
          <Card title="Informations">
            {photoUrl && <img className="ui-xp-photo" src={photoUrl} alt="" />}
            <Facts
              items={[
                { label: 'Prix', value: price },
                { label: 'Groupe', value: participants },
                { label: 'Durée', value: duration },
                { label: 'Pôle', value: team ?? 'Aucun pôle : la rémunération du porteur ne sera rattachée à aucun.' },
                { label: 'Rémunération', value: <Pay pay={pay} editUrl={urls.edit} /> },
              ]}
            />
          </Card>
          <Card title="Présentation">
            {descriptionHtml ? <RichTextView html={descriptionHtml} /> : <Empty>Pas encore de présentation.</Empty>}
          </Card>
        </div>
        <div className="ui-stack">
          <Site site={site} />
          <Card title="Prochaines réservations" badge={bookings.length || undefined}>
            {bookings.length === 0 && <Empty>Aucune réservation à venir.</Empty>}
            <Rows>
              {bookings.map((booking) => (
                <Row
                  key={booking.id}
                  title={`${booking.date} à ${booking.time}`}
                  href={booking.url}
                  sub={[[booking.client, plural(booking.participants, 'participant')].filter(Boolean).join(' · ')]}
                  status={<Status {...booking.status} />}
                />
              ))}
            </Rows>
          </Card>
          {carriers.length > 0 && (
            <Card title={carriers.length > 1 ? 'Porteur·euses' : 'Porteur·euse'}>
              <Rows>
                {carriers.map((carrier, index) => (
                  <Row key={index} lead={<Avatar person={carrier} />} title={carrier.name} sub={[carrier.summary]} />
                ))}
              </Rows>
            </Card>
          )}
        </div>
      </div>

      <section className="ui-card ui-xp-cal" aria-labelledby="disponibilites">
        <div className="ui-card-h ui-xp-h">
          <div>
            <h2 className="ui-h3" id="disponibilites">
              Disponibilités
            </h2>
            {calendar.blockHours && <p className="ui-hint">Des créneaux de {calendar.blockHours}, entre 8h et 22h. Clique sur une case pour en poser un, clique encore pour le retirer.</p>}
          </div>
          <MonthNav month={calendar} />
        </div>
        <div className="ui-card-b">
          {calendar.blockHours ? (
            <SlotGrid calendar={calendar} editable={canEdit} />
          ) : (
            <Empty>
              Renseigne la <a href={urls.edit}>durée de l’activité</a> en heures pour pouvoir poser des créneaux.
            </Empty>
          )}
        </div>
      </section>
    </>
  )
}

function Pay({ pay, editUrl }: { pay: Props['pay']; editUrl: string }) {
  return (
    <>
      <Money cents={pay.hourlyCents} />
      /h {pay.ownRate ? <Badge tone="teal">tarif propre à cette activité</Badge> : <span className="ui-muted">tarif général</span>}
      <br />
      {pay.feeCents === null ? (
        <span className="ui-warn-t">
          Sans durée en heures, rien n’est calculable : une réservation confirmée restera sans montant. <a href={editUrl}>Compléter la durée</a>
        </span>
      ) : (
        <span className="ui-muted">
          Soit <Money cents={pay.feeCents} /> par prestation ({pay.hours}), quel que soit le nombre de participants.
        </span>
      )}
    </>
  )
}

function Site({ site }: { site: Props['site'] }) {
  const { visits } = site
  return (
    <Card title="Sur le site">
      <div className="ui-xp-site">
        {site.publishedOn ? <Status kind="ok" label="Publiée" /> : <Status kind="off" label="Brouillon" />}
        {site.url ? (
          <>
            <p>
              En ligne depuis le {site.publishedOn} :{' '}
              <a href={site.url} target="_blank" rel="noreferrer">
                {site.url.replace('https://', '')}
              </a>
            </p>
            {visits ? (
              <p className="ui-muted">
                {plural(visits.recent, 'visite')} ces {visits.days} derniers jours, {visits.total} depuis le {visits.since}. {plural(visits.clicks, 'clic')} d’inscription ou de contact
                {visits.submissions > 0 && `, ${visits.submissions} formulaire${visits.submissions > 1 ? 's' : ''} envoyé${visits.submissions > 1 ? 's' : ''}`}.
              </p>
            ) : (
              <p className="ui-muted">Aucune visite de la fiche mesurée pour l’instant.</p>
            )}
            {site.statsUrl && (
              <p>
                <a href={site.statsUrl}>Statistiques du site</a>
              </p>
            )}
          </>
        ) : (
          <p>
            Cette activité n’est pas visible sur le site. Adresse prévue : <code>{site.path}</code>
          </p>
        )}
        {site.publishUrl && (
          <ActionButton small href={site.publishUrl}>
            Publier sur le site
          </ActionButton>
        )}
        {site.unpublishUrl && (
          <ActionButton small href={site.unpublishUrl} method="delete" confirm={{ title: 'Retirer cette activité du site ?', confirmLabel: 'Dépublier', danger: true }}>
            Dépublier
          </ActionButton>
        )}
      </div>
    </Card>
  )
}
