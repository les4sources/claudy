// Un chapitre du Guide, seul, et à droite le menu de sa section.
// Rendu par `Guide::PagesController#show` (`Guide::PageProps`).
import { Head } from '@inertiajs/react'

import { GuideText } from '../../../components/guide/GuideText'
import { SectionMenu, type MenuChapter } from '../../../components/guide/SectionMenu'
import type { ChapterIdentity, ChapterUrls, GuideLinkTo, Heading, Section } from '../../../components/guide/types'
import { Avatar, AvatarStack, Badge, Button, Empty, PageHeader, type AvatarPerson } from '../../../components/ui'

export type Props = {
  chapter: ChapterIdentity & {
    html: string | null
    signature: { by: AvatarPerson; at: string; viaClaude: boolean } | null
    contributors: AvatarPerson[]
    versions: number
  }
  menu: { chapters: MenuChapter[]; headings: Heading[]; otherSections: Section[] }
  previous: GuideLinkTo | null
  following: GuideLinkTo | null
  backlinks: (GuideLinkTo & { section: string })[]
  screens: { name: string; url: string | null }[]
  canWrite: boolean
  urls: ChapterUrls & { edit: string; newPage: string }
}

export default function Show({ chapter, menu, previous, following, backlinks, screens, canWrite, urls }: Props) {
  const { signature, contributors, section } = chapter
  return (
    <>
      <Head title={chapter.title} />
      <PageHeader
        crumbs={[{ label: 'Le Guide des 4 Sources', href: urls.root }, ...(section.draft ? [{ label: 'Brouillons', href: urls.drafts }] : []), { label: section.title, href: section.url }, { label: chapter.title }]}
        title={chapter.title}
        tags={section.draft && <Badge tone="yellow">Brouillon</Badge>}
        intro={
          signature && (
            <div className="ui-gd-chap-meta">
              <span className="ui-gd-by">
                <Avatar person={signature.by} small />
                <span>
                  {signature.by.name}
                  <span className="ui-muted"> · {signature.at}</span>
                </span>
              </span>
              {signature.viaClaude && <Badge>via Claude</Badge>}
              {contributors.length > 1 && (
                <span className="ui-gd-by">
                  <AvatarStack people={contributors.slice(0, 6)} small />
                  {contributors.length} personnes l’ont écrit
                </span>
              )}
            </div>
          )
        }
        actions={
          <>
            <Button icon="clock" href={urls.history}>
              {chapter.versions > 1 ? `Historique (${chapter.versions} versions)` : 'Historique'}
            </Button>
            {canWrite && (
              <Button variant="primary" icon="pencil" href={urls.edit}>
                Modifier
              </Button>
            )}
          </>
        }
      />
      <div className="ui-gd-layout">
        <div className="ui-gd-read">
          <article className="ui-gd-chap" aria-label={chapter.title}>
            {chapter.html ? (
              <GuideText html={chapter.html} />
            ) : (
              <Empty title="Encore à écrire" action={canWrite && <Button href={urls.edit}>Écrire ce chapitre</Button>}>
                Ce chapitre n’a pas encore de contenu.
              </Empty>
            )}
          </article>
          {(screens.length > 0 || backlinks.length > 0) && (
            <div className="ui-gd-refs">
              {screens.length > 0 && (
                <section className="ui-gd-menu-box">
                  <h2 className="ui-gd-menu-l">S’ouvre depuis les écrans</h2>
                  <ul className="ui-gd-menu-others">
                    {screens.map((screen) => (
                      <li key={screen.name}>{screen.url ? <a href={screen.url}>{screen.name}</a> : <span>{screen.name}</span>}</li>
                    ))}
                  </ul>
                </section>
              )}
              {backlinks.length > 0 && (
                <section className="ui-gd-menu-box">
                  <h2 className="ui-gd-menu-l">Chapitres qui renvoient ici</h2>
                  <ul className="ui-gd-menu-others">
                    {backlinks.map((other) => (
                      <li key={other.id}>
                        <a href={other.url}>
                          <span className="ui-muted">{other.section} › </span>
                          {other.title}
                        </a>
                      </li>
                    ))}
                  </ul>
                </section>
              )}
            </div>
          )}
          {(previous || following) && (
            <nav className="ui-gd-next" aria-label="Chapitres voisins">
              {previous && (
                <a href={previous.url}>
                  <small>← Précédent</small>
                  {previous.title}
                </a>
              )}
              {following && (
                <a href={following.url} className="is-next">
                  <small>Suivant →</small>
                  {following.title}
                </a>
              )}
            </nav>
          )}
        </div>
        <SectionMenu
          root={urls.root}
          section={section}
          chapters={menu.chapters}
          current={urls.show}
          headings={menu.headings}
          newPage={canWrite ? urls.newPage : null}
          otherSections={menu.otherSections}
        />
      </div>
    </>
  )
}
