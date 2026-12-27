// La place d'une fiche (une activité, un événement) sur les4sources.be : son
// adresse, ses visites, publier ou dépublier (`PublicationProps`).
import type { ReactNode } from 'react'

import { ActionButton, Card, Status } from '../ui'

export type Publication = {
  publishedOn: string | null
  path: string
  url: string | null
  visits: { recent: number; days: number; total: number; since: string; clicks: number; submissions: number } | null
  statsUrl: string | null
  publishUrl: string | null
  unpublishUrl: string | null
}

const plural = (count: number, word: string) => `${count} ${word}${count > 1 ? 's' : ''}`

export function PublicationCard({
  publication,
  words,
  children,
}: {
  publication: Publication
  words: { online: string; hidden: string; remove: string }
  // Ce qui manque avant de publier.
  children?: ReactNode
}) {
  const { publishedOn, path, url, visits, statsUrl, publishUrl, unpublishUrl } = publication
  return (
    <Card title="Sur le site">
      <div className="ui-xp-site">
        {publishedOn ? <Status kind="ok" label={words.online} /> : <Status kind="off" label="Brouillon" />}
        {url ? (
          <>
            <p>
              En ligne depuis le {publishedOn} :{' '}
              <a href={url} target="_blank" rel="noreferrer">
                {url.replace('https://', '')}
              </a>
            </p>
            {visits ? (
              <p className="ui-muted">
                {plural(visits.recent, 'visite')} ces {visits.days} derniers jours, {visits.total} depuis le {visits.since}. {plural(visits.clicks, 'clic')} d’inscription ou de contact
                {visits.submissions > 0 && `, ${plural(visits.submissions, 'formulaire')} ${visits.submissions > 1 ? 'envoyés' : 'envoyé'}`}.
              </p>
            ) : (
              <p className="ui-muted">Aucune visite de la fiche mesurée pour l’instant.</p>
            )}
            {statsUrl && (
              <p>
                <a href={statsUrl}>Statistiques du site</a>
              </p>
            )}
          </>
        ) : (
          <p>
            {words.hidden} Adresse prévue : <code>{path}</code>
          </p>
        )}
        {children}
        {publishUrl && (
          <ActionButton small href={publishUrl}>
            Publier sur le site
          </ActionButton>
        )}
        {unpublishUrl && (
          <ActionButton small href={unpublishUrl} method="delete" confirm={{ title: words.remove, confirmLabel: 'Dépublier', danger: true }}>
            Dépublier
          </ActionButton>
        )}
      </div>
    </Card>
  )
}
