// Une section du Guide (Michael 2026-12-17) : ses chapitres lus d'affilée,
// puis ses tableaux, et à droite le menu. Rendue par
// `Guide::ChaptersController#show`, données de `Guide::SectionProps`.
// Maquette des tableaux : https://claude.ai/artifact/5VU9YN8rRzH6Wi31teo23U
import { Head } from '@inertiajs/react'
import { useCallback, useEffect, useRef, useState } from 'react'

import { api } from '../../../components/guide_tables/api'
import { Glyph } from '../../../components/guide_tables/Glyph'
import { ImportDialog } from '../../../components/guide_tables/ImportDialog'
import { NewTableDialog } from '../../../components/guide_tables/NewTableDialog'
import { TableBlock } from '../../../components/guide_tables/TableBlock'
import type { GuidePageLink, Person, Table, TableContext } from '../../../components/guide_tables/types'
import { Avatar, type AvatarPerson } from '../../../components/ui'

type Chapter = {
  id: number
  number: number
  title: string
  url: string
  editUrl: string
  historyUrl: string
  html: string | null
  editor: AvatarPerson | null
  editedOn: string | null
}

export type Props = {
  section: { id: number; title: string; description: string; readers: string | null }
  chapters: Chapter[]
  otherSections: { title: string; url: string }[]
  tables: Table[]
  people: Person[]
  guidePages: GuidePageLink[]
  canWrite: boolean
  urls: { root: string; editSection: string; newPage: string; reorderPages: string; createTable: string; preview: string }
}

type Toast = { id: number; message: string; undo?: () => void }

export default function Show({ section, chapters, otherSections, tables: initialTables, people, guidePages, canWrite, urls }: Props) {
  const [tables, setTables] = useState(initialTables)
  const [versions, setVersions] = useState<Record<number, number>>({})
  const [pages, setPages] = useState(guidePages)
  const [wide, setWide] = useState(false)
  const [dialog, setDialog] = useState<null | { kind: 'new' } | { kind: 'import'; target: Table | null }>(null)
  const [toast, setToast] = useState<Toast | null>(null)
  const timer = useRef<number | undefined>(undefined)

  const notify = useCallback((message: string, undo?: () => void) => {
    window.clearTimeout(timer.current)
    setToast({ id: Date.now(), message, undo })
    timer.current = window.setTimeout(() => setToast(null), undo ? 8000 : 5000)
  }, [])
  useEffect(() => () => window.clearTimeout(timer.current), [])

  const createPage = useCallback(
    async (title: string) => {
      const table = tables[0]
      if (!table) return null
      try {
        const page = await api<GuidePageLink>(`${table.urls.update}/create_page`, 'POST', { title })
        setPages((previous) => [...previous, page])
        notify(`Chapitre « ${page.title} » créé dans cette section, à écrire.`)
        return page
      } catch (error) {
        notify((error as Error).message)
        return null
      }
    },
    [tables, notify],
  )

  const context: TableContext = { people, pages, canWrite, createPage }
  const sectionPages = pages.filter((page) => page.section === section.title && !chapters.some((chapter) => chapter.id === page.id))

  const replaceTable = (table: Table) => {
    setTables((previous) => previous.map((item) => (item.id === table.id ? table : item)))
    setVersions((previous) => ({ ...previous, [table.id]: (previous[table.id] ?? 0) + 1 }))
  }
  const jumpTo = (id: number) => setTimeout(() => document.getElementById(`tableau-${id}`)?.scrollIntoView({ behavior: 'smooth' }), 50)

  return (
    <>
      <Head title={section.title} />
      <header className="ui-phead">
        <div className="ui-phead-t">
          <p className="ui-over">
            <a href={urls.root} className="ui-gd-over">
              Le Guide des 4 Sources
            </a>
          </p>
          <h1 className="ui-h1">{section.title}</h1>
          {section.description && <p className="ui-gd-intro">{section.description}</p>}
          {section.readers && <p className="ui-muted ui-small">{section.readers}</p>}
        </div>
        {canWrite && (
          <div className="ui-actions">
            <a className="ui-btn" href={urls.editSection}>
              <Glyph d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z" size={16} />
              Modifier la section
            </a>
            <a className="ui-btn" href={urls.newPage}>
              <Glyph d="M12 5v14M5 12h14" size={16} />
              Ajouter un chapitre
            </a>
            <button type="button" className="ui-btn ui-btn-p" onClick={() => setDialog({ kind: 'new' })}>
              <Glyph d="M3 3h18v18H3zM3 9h18M3 15h18M9 3v18" size={16} />
              Ajouter un tableau
            </button>
          </div>
        )}
      </header>

      <div className={`ui-gd-layout${wide ? ' gt-wide' : ''}`} data-controller="guide-toc">
        <div className="ui-gd-read">
          {chapters.length === 0 && tables.length === 0 && (
            <section className="ui-card">
              <div className="ui-card-b">
                <p className="ui-empty">Cette section n’a pas encore de chapitre ni de tableau.</p>
              </div>
            </section>
          )}
          {chapters.map((chapter) => (
            <article
              key={chapter.id}
              className="ui-gd-chap"
              id={`chapitre-${chapter.id}`}
              data-guide-toc-target="section"
              aria-labelledby={`chapitre-${chapter.id}-t`}
            >
              <header className="ui-gd-chap-h">
                <p className="ui-over">Chapitre {chapter.number}</p>
                <h2 className="ui-gd-chap-t" id={`chapitre-${chapter.id}-t`}>
                  <a href={chapter.url}>{chapter.title}</a>
                </h2>
                <div className="ui-gd-chap-meta">
                  {chapter.editor && (
                    <span className="ui-gd-by">
                      <Avatar person={chapter.editor} small />
                      <span>
                        {chapter.editor.name}
                        {chapter.editedOn && <span className="ui-muted"> · {chapter.editedOn}</span>}
                      </span>
                    </span>
                  )}
                  <a href={chapter.historyUrl} className="ui-gd-chap-link">
                    Historique
                  </a>
                  {canWrite && (
                    <a href={chapter.editUrl} className="ui-gd-chap-link">
                      Modifier
                    </a>
                  )}
                </div>
              </header>
              {chapter.html ? (
                <div
                  className="guide-content prose prose-stone max-w-none prose-headings:font-semibold prose-a:text-emerald-700 prose-img:rounded-lg prose-img:shadow-sm"
                  // HTML rendu par Guide::Markdown (CommonMark, HTML brut interdit).
                  dangerouslySetInnerHTML={{ __html: chapter.html }}
                />
              ) : (
                <p className="ui-muted ui-small">Ce chapitre n’a pas encore de contenu.</p>
              )}
            </article>
          ))}

          {tables.map((table) => (
            <TableBlock
              key={`${table.id}-${versions[table.id] ?? 0}`}
              table={table}
              context={context}
              wide={wide}
              onToggleWide={() => setWide(!wide)}
              onImport={(target) => setDialog({ kind: 'import', target })}
              onChange={(next) => setTables((previous) => previous.map((item) => (item.id === next.id ? next : item)))}
              onDelete={async (target) => {
                try {
                  await api(target.urls.update, 'DELETE')
                  setTables((previous) => previous.filter((item) => item.id !== target.id))
                  notify(`Le tableau « ${target.title} » est retiré de la section.`)
                } catch (error) {
                  notify((error as Error).message)
                }
              }}
              notify={notify}
            />
          ))}
        </div>

        {!wide && (
          <nav className="ui-gd-menu" aria-label="Dans cette section">
            <a href={urls.root} className="ui-gd-back">
              <Glyph d="m15 18-6-6 6-6" size={16} />
              Toutes les sections
            </a>
            <div className="ui-gd-menu-box">
              <p className="ui-gd-menu-l">Dans cette section</p>
              <a href="#" className="ui-gd-menu-sec" onClick={(event) => (event.preventDefault(), window.scrollTo({ top: 0, behavior: 'smooth' }))}>
                {section.title}
              </a>
              {chapters.length === 0 && sectionPages.length === 0 ? (
                <p className="ui-muted ui-small">Aucun chapitre pour l’instant.</p>
              ) : (
                <div
                  data-controller={canWrite && chapters.length > 1 ? 'guide-sortable' : undefined}
                  data-guide-sortable-reload-value={canWrite && chapters.length > 1 ? 'true' : undefined}
                >
                  <ol
                    className="ui-gd-menu-list"
                    data-guide-sortable-target={canWrite && chapters.length > 1 ? 'pages' : undefined}
                    data-url={canWrite && chapters.length > 1 ? urls.reorderPages : undefined}
                  >
                    {chapters.map((chapter) => (
                      <li key={chapter.id} data-id={chapter.id}>
                        {canWrite && chapters.length > 1 && (
                          <button
                            type="button"
                            className="ui-gd-grip"
                            data-guide-sortable-handle="page"
                            title="Glisser pour déplacer le chapitre"
                            aria-label={`Déplacer « ${chapter.title} »`}
                          >
                            <svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                              {[6, 12, 18].flatMap((y) => [9, 15].map((x) => <circle key={`${x}-${y}`} cx={x} cy={y} r="1.8" />))}
                            </svg>
                          </button>
                        )}
                        <a href={`#chapitre-${chapter.id}`} className="ui-gd-menu-a" data-guide-toc-target="link">
                          <span className="ui-gd-menu-n">{chapter.number}</span>
                          <span>{chapter.title}</span>
                          {!chapter.html && <span className="gt-chip gt-t-yellow gt-chip-s">À écrire</span>}
                        </a>
                      </li>
                    ))}
                  </ol>
                  {sectionPages.map((page) => (
                    <a key={page.id} href={page.url} className="ui-gd-menu-a">
                      <span>{page.title}</span>
                      <span className="gt-chip gt-t-yellow gt-chip-s">À écrire</span>
                    </a>
                  ))}
                </div>
              )}
              {canWrite && (
                <a href={urls.newPage} className="ui-gd-menu-add">
                  <Glyph d="M12 5v14M5 12h14" size={15} />
                  Ajouter un chapitre
                </a>
              )}
            </div>

            {(tables.length > 0 || canWrite) && (
              <div className="ui-gd-menu-box">
                <p className="ui-gd-menu-l">Tableaux</p>
                {tables.length === 0 && <p className="ui-muted ui-small">Aucun tableau pour l’instant.</p>}
                <ul className="ui-gd-menu-list">
                  {tables.map((table) => (
                    <li key={table.id}>
                      <a href={`#tableau-${table.id}`} className="ui-gd-menu-a gt-menu-t">
                        <span>{table.title}</span>
                        <span className="gt-sub">
                          {table.rows.length} ligne{table.rows.length > 1 ? 's' : ''}
                        </span>
                      </a>
                    </li>
                  ))}
                </ul>
                {canWrite && (
                  <button type="button" className="ui-gd-menu-add gt-menu-add" onClick={() => setDialog({ kind: 'new' })}>
                    <Glyph d="M12 5v14M5 12h14" size={15} />
                    Ajouter un tableau
                  </button>
                )}
              </div>
            )}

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
        )}
      </div>

      {dialog?.kind === 'new' && (
        <NewTableDialog
          url={urls.createTable}
          onClose={() => setDialog(null)}
          onFromFile={() => setDialog({ kind: 'import', target: null })}
          onCreated={(table) => {
            setTables((previous) => [...previous, table])
            setDialog(null)
            jumpTo(table.id)
          }}
        />
      )}
      {dialog?.kind === 'import' && (
        <ImportDialog
          tables={tables}
          target={dialog.target}
          people={people}
          urls={urls}
          onClose={() => setDialog(null)}
          onCreated={(table) => {
            setTables((previous) => [...previous, table])
            setDialog(null)
            notify(`${table.rows.length} lignes importées dans « ${table.title} ».`)
            jumpTo(table.id)
          }}
          onReplaced={(table) => {
            replaceTable(table)
            setDialog(null)
            notify(`Lignes ajoutées à « ${table.title} ».`)
            jumpTo(table.id)
          }}
        />
      )}

      {toast && (
        <div className="gt-toast" role="status" key={toast.id}>
          {toast.message}
          {toast.undo && (
            <button
              type="button"
              className="gt-toast-b"
              onClick={() => {
                toast.undo?.()
                setToast(null)
              }}
            >
              Annuler
            </button>
          )}
        </div>
      )}
    </>
  )
}
