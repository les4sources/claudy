// Les sections du Guide en brouillon (Michael, 2026-12-29) : hors du Guide
// publié, ouvertes à qui l'écrit seulement.
// Rendu par `Guide::ChaptersController#drafts` (`Guide::HomeProps#drafts`).
import { Head } from '@inertiajs/react'

import { ActionButton, Button, Card, Empty, PageHeader, Row, Rows } from '../../../components/ui'
import type { SectionCard } from '../pages/index'

export type Props = {
  sections: (SectionCard & { publishUrl: string })[]
  urls: { root: string }
}

export default function Drafts({ sections, urls }: Props) {
  return (
    <>
      <Head title="Brouillons du Guide" />
      <PageHeader
        crumbs={[{ label: 'Le Guide des 4 Sources', href: urls.root }, { label: 'Brouillons' }]}
        title="Brouillons du Guide"
        intro={<p>Ces sections ne sont pas dans le Guide publié. Seuls les Sourciers peuvent les ouvrir, les modifier et les publier.</p>}
      />
      {sections.length === 0 ? (
        <Empty title="Aucune section en brouillon" action={<Button href={urls.root}>Retour au Guide</Button>}>
          Pour en mettre une de côté, ouvre-la et choisis « Dépublier ».
        </Empty>
      ) : (
        <Card title={sections.length === 1 ? '1 section en brouillon' : `${sections.length} sections en brouillon`}>
          <Rows>
            {sections.map((section) => (
              <Row
                key={section.id}
                icon="book"
                title={section.title}
                href={section.url}
                sub={[section.description, details(section)]}
                aside={
                  <ActionButton small href={section.publishUrl} method="patch">
                    Publier
                  </ActionButton>
                }
              />
            ))}
          </Rows>
        </Card>
      )}
    </>
  )
}

const details = ({ count, edited }: SectionCard) =>
  [count === 0 ? 'Aucun chapitre' : count === 1 ? '1 chapitre' : `${count} chapitres`, edited && `modifiée par ${edited.by.name}, ${edited.on}`]
    .filter(Boolean)
    .join(' · ')
