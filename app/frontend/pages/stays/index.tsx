// SÉJOURS : la liste, un trimestre à la fois. Une recherche porte sur toute la
// période. Une ligne ouvre la fiche du séjour en panneau.
// Rendu par `StaysController#index` (`Stays::ListProps`).
import { Head, Link } from '@inertiajs/react'
import type { HTMLAttributes } from 'react'

import { CategoryCell } from '../../components/stays/CategoryCell'
import { Composition, type Slot } from '../../components/stays/Composition'
import type { StatusOf } from '../../components/stays/types'
import {
  Badge,
  Button,
  ChipFilter,
  Empty,
  FilterBar,
  Icon,
  Money,
  Notice,
  OPEN_STAY,
  PageHeader,
  PLATFORMS,
  PlatformIcon,
  SearchFilter,
  Segmented,
  Status,
  StayModal,
  Table,
  type Chip,
  type Platform,
  type Segment,
  type SelectOption,
} from '../../components/ui'
import { formatCents } from '../../utils/money'

export type StayRow = {
  id: number
  url: string
  name: string
  email: string | null
  platform: Platform | null
  referral: string | null
  month: string
  dates: string
  status: StatusOf
  canceled: boolean
  deadline: string | null
  category: string
  categoryUrl: string
  composition: Slot[]
  totalCents: number
  dueCents: number
  settled: boolean
  invoice: StatusOf | null
}

export type Props = {
  stays: StayRow[]
  dueCents: number | null
  query: string
  // Un numéro de séjour tapé : lui seul, quels que soient les filtres.
  number: number | null
  filtered: boolean
  // Rien pendant une recherche : elle porte sur toute la période.
  period: { year: number; previous: string; next: string; today: string | null; quarters: Segment[] } | null
  statuses: Segment[]
  toggles: Chip[]
  referral: { label: string; rateLabel: string; dueCents: number; dueCount: number; pendingCount: number } | null
  categories: SelectOption[]
  urls: { new: string; recent: string; clear: string; bookings: string; spaceBookings: string }
}

const plural = (count: number, word: string) => `${count} ${word}${count > 1 ? 's' : ''}`

export default function Index({ stays, dueCents, query, number, filtered, period, statuses, toggles, referral, categories, urls }: Props) {
  const phrase = number
    ? `Le séjour numéro ${number}. Les filtres ne s’appliquent pas.`
    : `${plural(stays.length, query ? 'résultat' : 'séjour')} ${query ? 'sur toute la période' : 'sur ce trimestre'}${dueCents === null ? '' : `, ${formatCents(dueCents)} à encaisser`}.`

  return (
    <StayModal>
      <Head title="Séjours" />
      <PageHeader
        title="Séjours"
        phrase={phrase}
        actions={
          <>
            <Button href={urls.recent}>Derniers créés</Button>
            <Button variant="primary" icon="plus" href={urls.new}>
              Nouveau séjour
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <FilterBar>
          <SearchFilter value={query} label="Chercher un séjour" placeholder="Numéro, nom, groupe, email, note…" />
          <Segmented label="Statut" items={statuses} />
          <ChipFilter label="Autres filtres" chips={toggles} />
        </FilterBar>
        {period && (
          <div className="ui-sy-bar">
            <span className="ui-sy-year">
              <Link className="ui-ibtn" href={period.previous} aria-label="Année précédente" title="Année précédente">
                <Icon name="left" size={18} />
              </Link>
              <b>{period.year}</b>
              <Link className="ui-ibtn" href={period.next} aria-label="Année suivante" title="Année suivante">
                <Icon name="right" size={18} />
              </Link>
            </span>
            <Segmented label="Trimestre" items={period.quarters} />
            {period.today && (
              <Button variant="ghost" href={period.today}>
                Ce trimestre
              </Button>
            )}
          </div>
        )}
        {referral && (
          <Notice tone="ok" title={`Commission ${referral.label} due : ${formatCents(referral.dueCents)}, sur ${plural(referral.dueCount, 'séjour')}`}>
            {referral.rateLabel} de l’hébergement, sur les séjours confirmés et entièrement payés.
            {referral.pendingCount > 0 && ` Pas encore due pour ${plural(referral.pendingCount, 'autre')}.`}
          </Notice>
        )}
        <section className="ui-card ui-list-card ui-sy-list" aria-label="Les séjours">
          <Table
            caption="Les séjours"
            rows={stays}
            rowKey={(stay) => stay.id}
            group={(stay) => stay.month}
            rowClass={(stay) => (stay.canceled ? 'is-muted' : undefined)}
            rowProps={(stay) => ({ 'data-stay-url': stay.url, 'data-action': 'click->stay-details#openFromRow' }) as HTMLAttributes<HTMLTableRowElement>}
            empty={
              <Empty title="Aucun séjour">
                {query ? 'Rien ne correspond à cette recherche avec ces filtres.' : filtered ? 'Rien ne correspond à ces filtres sur ce trimestre.' : 'Rien sur ce trimestre.'}
              </Empty>
            }
            columns={[
              {
                key: 'name',
                label: 'Client',
                render: (stay) => (
                  <>
                    <span className="ui-sy-who">
                      <a href={stay.url} {...OPEN_STAY}>
                        {stay.name}
                      </a>
                      {stay.platform && (
                        <span title={`Réservé par ${PLATFORMS[stay.platform]}`} role="img" aria-label={PLATFORMS[stay.platform]}>
                          <PlatformIcon platform={stay.platform} />
                        </span>
                      )}
                      {stay.referral && <Badge tone="green">Via {stay.referral}</Badge>}
                    </span>
                    {stay.email && <small className="ui-xp-sub">{stay.email}</small>}
                  </>
                ),
              },
              {
                key: 'dates',
                label: 'Dates',
                mobile: 'bare',
                render: (stay) => (
                  <>
                    <span className="ui-nowrap">{stay.dates}</span>
                    {stay.deadline && <span className="ui-sy-late">{stay.deadline}</span>}
                  </>
                ),
              },
              { key: 'status', label: 'Statut', mobile: 'bare', render: (stay) => (
                  <span className="ui-sy-states">
                    <Status {...stay.status} />
                    {stay.invoice && <Status {...stay.invoice} />}
                  </span>
                ),
              },
              { key: 'category', label: 'Catégorie', render: (stay) => <CategoryCell name={stay.name} value={stay.category} url={stay.categoryUrl} options={categories} /> },
              { key: 'composition', label: 'Composition', mobile: 'bare', render: (stay) => <Composition slots={stay.composition} /> },
              {
                key: 'amount',
                label: 'Montant',
                align: 'right',
                mobile: 'aside',
                render: (stay) => (
                  <>
                    {stay.settled ? (
                      <span className="ui-sy-paid" title="Entièrement payé">
                        <Icon name="check" size={15} />
                        <span className="ui-sr">Entièrement payé :</span>
                        <Money cents={stay.totalCents} />
                      </span>
                    ) : (
                      <Money cents={stay.totalCents} />
                    )}
                    {stay.dueCents > 0 && !stay.canceled && <span className="ui-sy-due">Reste {formatCents(stay.dueCents)}</span>}
                  </>
                ),
              },
            ]}
          />
        </section>
        <p className="ui-hint ui-body">
          Les réservations d’avant les séjours : <a href={urls.bookings}>hébergements</a>, <a href={urls.spaceBookings}>espaces</a>.
        </p>
      </div>
    </StayModal>
  )
}
