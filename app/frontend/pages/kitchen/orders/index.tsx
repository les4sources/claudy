// La page Cuisine : toutes les demandes à venir, rangées par statut. Deux vues
// (Cuisine, Accueil), chacune avec ses gestes ; le passé et les annulés au pied.
// Données : `Kitchen::BoardProps`.
import { Head, Link } from '@inertiajs/react'

import { BoardSection } from '../../../components/kitchen/Board'
import type { BoardData } from '../../../components/kitchen/types'
import { Button, ChipFilter, Icon, Money, PageHeader, Segmented, StayModal } from '../../../components/ui'

export default function Index({ today, view, phrase, waiting, views, filters, sections, totalCents, archives, oldArchivesUrl, people, urls }: BoardData) {
  const tables = sections.filter((section) => section.layout === 'table')
  const cards = sections.filter((section) => section.layout === 'cards')
  const shared = { people, staySearchUrl: urls.staySearch }
  return (
    <StayModal>
      <Head title="Cuisine" />
      <PageHeader
        over={today}
        title="Cuisine"
        phrase={phrase}
        waiting={waiting ?? undefined}
        actions={
          <>
            <Button icon="receipt" href={urls.reporting}>
              Bilan
            </Button>
            <Button variant="primary" icon="plus" href={urls.newOrder}>
              Nouvelle demande
            </Button>
          </>
        }
      />
      <div className="ui-kt-bar">
        <Segmented label="Vue" items={views.map((item) => ({ ...item, count: item.count ?? undefined }))} />
        {filters && (
          <ChipFilter label={filters.label} chips={filters.items.map((item) => ({ label: item.label, href: item.href, on: item.current, count: item.count ?? undefined }))} />
        )}
      </div>

      {tables.map((section) => (
        <BoardSection
          key={section.status}
          section={section}
          {...shared}
          footer={
            section.status === 'planned' && totalCents !== null ? (
              <p className="ui-kt-total">
                Total facturable : <Money cents={totalCents} strong />
              </p>
            ) : undefined
          }
        />
      ))}
      {cards.length > 0 && (
        <div className="ui-kt-pair">
          {cards.map((section) => (
            <BoardSection key={section.status} section={section} {...shared} />
          ))}
        </div>
      )}
      {view === 'past' && oldArchivesUrl && (
        <Link className="ui-card-link" href={oldArchivesUrl} preserveScroll>
          Voir les archives de plus de 12 mois
        </Link>
      )}

      <nav className="ui-kt-arch" aria-label="Archives">
        {archives.map((archive) => (
          <Link key={archive.href} className="ui-chip" href={archive.href} aria-current={archive.current ? 'page' : undefined}>
            <Icon name="clock" size={16} />
            {archive.label}
            <span className="ui-seg-n">{archive.count}</span>
          </Link>
        ))}
      </nav>
    </StayModal>
  )
}
