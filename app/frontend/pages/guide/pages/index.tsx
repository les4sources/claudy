// Le Guide des 4 Sources (Michael, 2026-11-12) : toutes ses sections, une carte
// chacune ; la carte ouvre sa section, où l'on lit ses chapitres.
// Rendu par `Guide::PagesController#index` (`Guide::HomeProps`).
import { Head } from '@inertiajs/react'

import { Grip } from '../../../components/guide/Grip'
import { useReorder } from '../../../components/guide/reorder'
import { Avatar, Button, Card, Empty, FilterBar, Icon, PageHeader, Row, Rows, SearchFilter, type AvatarPerson } from '../../../components/ui'

export type SectionCard = {
  id: number
  title: string
  url: string
  description: string | null
  chapters: string[]
  count: number
  edited: { by: AvatarPerson; on: string } | null
  // Pour qui écrit le Guide seulement.
  readers: string | null
}

export type Props = {
  query: string
  results: { id: number; title: string; section: string; excerpt: string; url: string }[] | null
  sections: SectionCard[]
  recent: { id: number; title: string; section: string; url: string; by: AvatarPerson; ago: string }[]
  closed: boolean
  canWrite: boolean
  // Combien de sections en brouillon ; 0 pour qui lit seulement.
  drafts: number
  urls: { root: string; newSection: string; newPage: string; reorder: string; drafts: string }
}

export default function Index({ query, results, sections, recent, closed, canWrite, drafts, urls }: Props) {
  return (
    <>
      <Head title="Le Guide des 4 Sources" />
      <PageHeader
        title="Le Guide des 4 Sources"
        intro={<p>Le manuel du collectif : les procédures, l’arrivée et le départ, les coordonnées administratives, et tout ce qu’on se transmet pour faire vivre le lieu.</p>}
        actions={
          canWrite && (
            <>
              {drafts > 0 && (
                <Button variant="ghost" href={urls.drafts}>
                  Brouillons ({drafts})
                </Button>
              )}
              <Button icon="plus" href={urls.newSection}>
                Nouvelle section
              </Button>
              {sections.length > 0 && (
                <Button variant="primary" icon="pencil" href={urls.newPage}>
                  Nouveau chapitre
                </Button>
              )}
            </>
          )
        }
      />
      <div className="ui-stack">
        <FilterBar>
          <SearchFilter value={query} label="Chercher dans le Guide" placeholder="Chercher dans le Guide…" />
        </FilterBar>
        {results ? (
          <Results query={query} results={results} />
        ) : sections.length === 0 ? (
          <Empty title={closed ? 'Rien d’ouvert à ton rôle' : 'Le Guide est encore vide'} action={canWrite && <Button href={urls.newSection}>Créer la première section</Button>}>
            {closed
              ? 'Les Sourciers choisissent qui lit chaque section : demande-leur.'
              : canWrite
                ? 'Commence par une section, par exemple « Procédures » ou « Arriver aux 4 Sources ».'
                : 'Les Sourciers y rangeront bientôt les procédures et les infos utiles.'}
          </Empty>
        ) : (
          <div className="ui-split ui-gd-home">
            <Sections sections={sections} canWrite={canWrite} url={urls.reorder} />
            <aside className="ui-stack" aria-label="Modifié récemment">
              <Card title="Modifié récemment">
                {recent.length === 0 ? (
                  <Empty>Rien pour l’instant.</Empty>
                ) : (
                  <Rows>
                    {recent.map((page) => (
                      <Row key={page.id} lead={<Avatar person={page.by} />} title={page.title} href={page.url} sub={[page.section, `${page.by.name}, ${page.ago}`]} />
                    ))}
                  </Rows>
                )}
              </Card>
            </aside>
          </div>
        )}
      </div>
    </>
  )
}

function Results({ query, results }: { query: string; results: NonNullable<Props['results']> }) {
  if (results.length === 0) return <Empty title="Rien ne correspond">Aucun chapitre ne contient « {query} ». Essaie avec un autre mot.</Empty>
  return (
    <Card title={results.length === 1 ? '1 chapitre trouvé' : `${results.length} chapitres trouvés`}>
      <Rows>
        {results.map((page) => (
          <Row key={page.id} icon="book" title={page.title} href={page.url} sub={[page.section, page.excerpt]} />
        ))}
      </Rows>
    </Card>
  )
}

function Sections({ sections, canWrite, url }: { sections: SectionCard[]; canWrite: boolean; url: string }) {
  const reorder = useReorder(
    sections.map((section) => section.id),
    url,
  )
  const sortable = canWrite && sections.length > 1
  return (
    <div className="ui-gd-grid">
      {sections.map((section) => (
        <article key={section.id} className="ui-gd-card" {...(sortable && reorder.place(section.id))}>
          <div className="ui-gd-card-top">
            <span className="ui-gd-card-ico">
              <Icon name="book" size={20} />
            </span>
            {sortable && <Grip label={section.title} {...reorder.grip(section.id)} />}
          </div>
          <h2 className="ui-gd-card-t">
            <a className="ui-gd-card-a" href={section.url} draggable={false}>
              {section.title}
            </a>
          </h2>
          {section.description && <p className="ui-gd-card-d">{section.description}</p>}
          {section.count > 0 && (
            <ol className="ui-gd-card-l">
              {section.chapters.map((title, index) => (
                <li key={index}>{title}</li>
              ))}
              {section.count > section.chapters.length && <li className="ui-gd-card-more">{more(section.count - section.chapters.length)}</li>}
            </ol>
          )}
          <footer className="ui-gd-card-f">
            <span className="ui-gd-card-n">{section.count === 0 ? 'Aucun chapitre' : section.count === 1 ? '1 chapitre' : `${section.count} chapitres`}</span>
            {section.edited && (
              <span className="ui-gd-by" title={`Modifiée par ${section.edited.by.name}`}>
                <Avatar person={section.edited.by} small />
                {section.edited.on}
              </span>
            )}
          </footer>
          {section.readers && <p className="ui-gd-card-who">{section.readers}</p>}
        </article>
      ))}
    </div>
  )
}

const more = (count: number) => `et ${count} autre${count > 1 ? 's' : ''}`
