// Une version d'un chapitre du Guide, lisible telle qu'elle était.
// Rendue par `Guide::RevisionsController#show` (`Guide::PageProps`).
import { Head } from '@inertiajs/react'

import { GuideText } from '../../../components/guide/GuideText'
import { RestoreButton } from '../../../components/guide/RestoreButton'
import type { ChapterIdentity, ChapterUrls, Version } from '../../../components/guide/types'
import { Badge, Empty, PageHeader } from '../../../components/ui'

export type Props = { chapter: ChapterIdentity; revision: Version & { title: string; html: string }; canWrite: boolean; urls: ChapterUrls }

export default function Show({ chapter, revision, canWrite, urls }: Props) {
  return (
    <>
      <Head title={`Version ${revision.number} · ${chapter.title}`} />
      <PageHeader
        crumbs={[
          { label: 'Le Guide des 4 Sources', href: urls.root },
          { label: chapter.section.title, href: chapter.section.url },
          { label: chapter.title, href: urls.show },
          { label: 'Historique', href: urls.history },
          { label: `Version ${revision.number}` },
        ]}
        tags={
          <>
            {revision.current ? <Badge tone="green">Version actuelle</Badge> : <Badge>Ancienne version</Badge>}
            {revision.viaClaude && <Badge>via Claude</Badge>}
          </>
        }
        title={revision.title}
        phrase={`Version ${revision.number}, par ${revision.by.name} le ${revision.at}.`}
        intro={revision.summary && <p>{revision.summary}</p>}
        actions={canWrite && !revision.current && <RestoreButton version={revision} variant="primary" />}
      />
      <article className="ui-gd-chap" aria-label={revision.title}>
        {revision.html ? <GuideText html={revision.html} /> : <Empty>Cette version n’avait pas de contenu.</Empty>}
      </article>
    </>
  )
}
