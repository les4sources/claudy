// Le menu de droite du Guide (Michael, 2026-11-12) : revenir à toutes les
// sections, sauter d'un chapitre à l'autre, passer à une autre section. Sur une
// section, les liens descendent dans la page et suivent la lecture ; sur un
// chapitre seul, ils ouvrent les autres, et celui qu'on lit déplie ses intertitres.
import type { ReactNode } from 'react'

import { Icon } from '../ui'
import { Grip } from './Grip'
import type { Reorder } from './reorder'
import type { Heading, Section } from './types'

export type MenuChapter = { id: number; number?: number; title: string; url: string; empty: boolean }

export function SectionMenu({
  root,
  section,
  chapters,
  current,
  headings = [],
  reorder,
  newPage,
  otherSections,
  children,
}: {
  root: string
  // Sans `url`, on y est déjà : le titre remonte en haut.
  section: { title: string; url?: string }
  chapters: MenuChapter[]
  // L'adresse du chapitre qu'on lit.
  current: string | null
  headings?: Heading[]
  reorder?: Reorder
  // Vide pour qui lit seulement.
  newPage: string | null
  otherSections: Section[]
  children?: ReactNode
}) {
  return (
    <nav className="ui-gd-menu" aria-label="Dans cette section">
      <a href={root} className="ui-gd-back">
        <Icon name="left" size={16} />
        Toutes les sections
      </a>
      <div className="ui-gd-menu-box">
        <p className="ui-gd-menu-l">Dans cette section</p>
        {section.url ? (
          <a href={section.url} className="ui-gd-menu-sec">
            {section.title}
          </a>
        ) : (
          <a href="#" className="ui-gd-menu-sec" onClick={(event) => (event.preventDefault(), window.scrollTo({ top: 0, behavior: 'smooth' }))}>
            {section.title}
          </a>
        )}
        {chapters.length === 0 && <p className="ui-muted ui-small">Aucun chapitre pour l’instant.</p>}
        <ol className="ui-gd-menu-list">
          {chapters.map((chapter) => {
            const here = chapter.url === current
            const sortable = reorder && chapter.number !== undefined
            return (
              <li key={chapter.id} {...(sortable && reorder.place(chapter.id))}>
                {sortable && <Grip label={chapter.title} size={12} {...reorder.grip(chapter.id)} />}
                <a href={chapter.url} className="ui-gd-menu-a" aria-current={here ? (chapter.url.startsWith('#') ? 'location' : 'page') : undefined}>
                  {chapter.number !== undefined && <span className="ui-gd-menu-n">{chapter.number}</span>}
                  <span>{chapter.title}</span>
                  {chapter.empty && <span className="gt-chip gt-t-yellow gt-chip-s">À écrire</span>}
                </a>
                {here && headings.length > 1 && (
                  <ul className="ui-gd-menu-sub">
                    {headings.map((heading) => (
                      <li key={heading.anchor} className={heading.level > 2 ? 'is-h3' : undefined}>
                        <a href={`#${heading.anchor}`}>{heading.text}</a>
                      </li>
                    ))}
                  </ul>
                )}
              </li>
            )
          })}
        </ol>
        {newPage && (
          <a href={newPage} className="ui-gd-menu-add">
            <Icon name="plus" size={15} />
            Ajouter un chapitre
          </a>
        )}
      </div>
      {children}
      {otherSections.length > 0 && (
        <div className="ui-gd-menu-box">
          <p className="ui-gd-menu-l">Autres sections</p>
          <ul className="ui-gd-menu-others">
            {otherSections.map((other) => (
              <li key={other.url}>
                <a href={other.url}>{other.title}</a>
              </li>
            ))}
          </ul>
        </div>
      )}
    </nav>
  )
}
