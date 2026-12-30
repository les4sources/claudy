// La page d'un événement sur les4sources.be et ses visiteurs, comptés par
// Plausible (`Plausible::PageVisits`, `Settings::EventProps`).
import { formatNumber } from '../reports/scale'
import { Button, Card, Facts, Stat, Stats } from '../ui'

export type WebPage = { url: string; statsUrl: string }
export type WebPageVisits = {
  data: { visitors: number; pageviews: number; recent: number; sources: { label: string; visitors: number }[] } | null
  // Pourquoi il n'y a pas de chiffres.
  error: string | null
}

export function WebPageCard({ page, visits, editUrl }: { page: WebPage | null; visits?: WebPageVisits; editUrl: string }) {
  return (
    <Card title="Page web">
      <div className="ui-xp-site">
        {page ? (
          <>
            <a href={page.url} target="_blank" rel="noopener">
              {page.url.replace('https://www.', '')}
            </a>
            <Visits visits={visits} />
            <a href={page.statsUrl} target="_blank" rel="noopener">
              Voir dans Plausible
            </a>
          </>
        ) : (
          <>
            <p className="ui-muted">Renseigne l’adresse de sa page sur les4sources.be pour suivre ses visites.</p>
            <Button small href={editUrl}>
              Ajouter la page web
            </Button>
          </>
        )}
      </div>
    </Card>
  )
}

function Visits({ visits }: { visits?: WebPageVisits }) {
  if (!visits) return <p className="ui-muted">Lecture des visites…</p>
  if (!visits.data) return <p className="ui-warn-t">{visits.error}</p>
  const { visitors, pageviews, recent, sources } = visits.data
  if (pageviews === 0) return <p className="ui-muted">Aucune visite pour l’instant.</p>
  return (
    <div className="w-full space-y-3">
      <Stats label="Visites de la page">
        <Stat label="Visiteurs" value={formatNumber(visitors)} sub={`dont ${formatNumber(recent)} ces 30 derniers jours`} />
        <Stat label="Pages vues" value={formatNumber(pageviews)} />
      </Stats>
      {sources.length > 0 && (
        <div>
          <span className="ui-label">D’où ils viennent</span>
          <Facts items={sources.map(({ label, visitors: count }) => ({ label, value: formatNumber(count) }))} />
        </div>
      )}
    </div>
  )
}
