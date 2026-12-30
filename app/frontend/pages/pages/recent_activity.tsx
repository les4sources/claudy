// « Activité récente » : ce qui a changé dans Claudy ces 14 derniers jours, un
// jour après l'autre. Rendu par `PagesController#recent_activity` ; les phrases
// viennent de `RecentActivity::Feed`.
import { Head } from '@inertiajs/react'

import { Card, Empty, Icon, PageHeader, PLATFORMS, PlatformIcon, Rows, type IconName, type Platform } from '../../components/ui'
import { familyOf } from '../../components/ui/family'

type Entry = {
  id: number
  icon: IconName
  at: string
  before: string | null
  label: string
  href: string | null
  platform: Platform | null
  after: string | null
  detail: string | null
}

export type Props = { days: { key: string; label: string; entries: Entry[] }[] }

export default function RecentActivity({ days }: Props) {
  return (
    <>
      <Head title="Activité récente" />
      <PageHeader title="Activité récente" phrase="Ce qui a bougé dans Claudy ces 14 derniers jours." />
      <div className="ui-stack">
        {days.length === 0 && <Empty title="Rien de neuf">Personne n’a rien ajouté ni changé ces 14 derniers jours.</Empty>}
        {days.map((day) => (
          <Card key={day.key} title={day.label} badge={day.entries.length}>
            <Rows>
              {day.entries.map((entry) => (
                <EntryRow key={entry.id} entry={entry} />
              ))}
            </Rows>
          </Card>
        ))}
      </div>
    </>
  )
}

// Une phrase avec son lien au milieu : `Row` met le lien sur tout le titre.
function EntryRow({ entry }: { entry: Entry }) {
  const family = familyOf(entry.icon)
  return (
    <div className="ui-row">
      <span className="ui-time">{entry.at}</span>
      <span className={`ui-row-ico${family ? ` ui-fam-${family}` : ''}`}>
        <Icon name={entry.icon} size={16} />
      </span>
      <span className="ui-row-m">
        <span className="ui-body">
          {entry.before && `${entry.before} `}
          {entry.href ? (
            <a className="ui-row-t" href={entry.href}>
              {entry.label}
            </a>
          ) : (
            <b>{entry.label}</b>
          )}
          {entry.platform && (
            <span className="ui-act-ota" title={PLATFORMS[entry.platform]} role="img" aria-label={PLATFORMS[entry.platform]}>
              <PlatformIcon platform={entry.platform} />
            </span>
          )}
          {entry.after && ` ${entry.after}`}
        </span>
        {entry.detail && <span className="ui-row-s">{entry.detail}</span>}
      </span>
    </div>
  )
}
