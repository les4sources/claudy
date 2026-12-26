// L'historique d'un chapitre du Guide : chaque enregistrement, qui, quand,
// pourquoi. Rendu par `Guide::RevisionsController#index` (`Guide::PageProps`).
import { Head } from '@inertiajs/react'

import { RestoreButton } from '../../../components/guide/RestoreButton'
import type { ChapterIdentity, ChapterUrls, Version } from '../../../components/guide/types'
import { Avatar, Badge, PageHeader, Row, Rows } from '../../../components/ui'

export type Props = { chapter: ChapterIdentity; revisions: Version[]; canWrite: boolean; urls: ChapterUrls }

export default function Index({ chapter, revisions, canWrite, urls }: Props) {
  return (
    <>
      <Head title={`Historique · ${chapter.title}`} />
      <PageHeader
        crumbs={[
          { label: 'Le Guide des 4 Sources', href: urls.root },
          { label: chapter.section.title, href: chapter.section.url },
          { label: chapter.title, href: urls.show },
          { label: 'Historique' },
        ]}
        title="Historique"
        phrase={`« ${chapter.title} », ${revisions.length === 1 ? 'une seule version' : `${revisions.length} versions`}.`}
        intro={<p>Chaque enregistrement garde le chapitre entier tel qu’il était. Revenir à une version en crée une nouvelle : rien ne s’efface.</p>}
      />
      <section className="ui-card ui-gd-versions" aria-label="Les versions">
        <Rows>
          {revisions.map((version) => (
            <Row
              key={version.id}
              lead={<Avatar person={version.by} />}
              title={`Version ${version.number}`}
              href={version.url}
              sub={[`${version.by.name}, le ${version.at}`, version.summary, version.oldTitle && `Titre d’alors : « ${version.oldTitle} »`]}
              status={
                (version.current || version.viaClaude) && (
                  <span className="ui-badges">
                    {version.current && <Badge tone="green">Version actuelle</Badge>}
                    {version.viaClaude && <Badge>via Claude</Badge>}
                  </span>
                )
              }
              aside={canWrite && !version.current && <RestoreButton version={version} />}
            />
          ))}
        </Rows>
      </section>
    </>
  )
}
