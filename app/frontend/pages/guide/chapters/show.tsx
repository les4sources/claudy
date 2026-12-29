// Une section du Guide (Michael 2026-12-17) : ses chapitres lus d'affilée,
// puis ses tableaux, et à droite le menu. Rendue par
// `Guide::ChaptersController#show`, données de `Guide::SectionProps`.
// Maquette des tableaux : https://claude.ai/artifact/5VU9YN8rRzH6Wi31teo23U
import { Head } from '@inertiajs/react'
import { useCallback, useState } from 'react'

import { GuideText } from '../../../components/guide/GuideText'
import { useReading } from '../../../components/guide/reading'
import { useReorder } from '../../../components/guide/reorder'
import { SectionMenu } from '../../../components/guide/SectionMenu'
import { api } from '../../../components/guide_tables/api'
import { Glyph } from '../../../components/guide_tables/Glyph'
import { ImportDialog } from '../../../components/guide_tables/ImportDialog'
import { NewTableDialog } from '../../../components/guide_tables/NewTableDialog'
import { TableBlock } from '../../../components/guide_tables/TableBlock'
import type { GuidePageLink, Person, Table, TableContext } from '../../../components/guide_tables/types'
import { ActionButton, Avatar, type AvatarPerson, Badge, Button, Empty, Notice, PageHeader, Toast } from '../../../components/ui'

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
  section: { id: number; title: string; description: string; draft: boolean; readers: string | null }
  chapters: Chapter[]
  otherSections: { title: string; url: string }[]
  tables: Table[]
  people: Person[]
  guidePages: GuidePageLink[]
  canWrite: boolean
  urls: { root: string; drafts: string; publish: string; unpublish: string; editSection: string; newPage: string; reorderPages: string; createTable: string; preview: string }
}

type Message = { id: number; message: string; undo?: () => void }

export default function Show({ section, chapters, otherSections, tables: initialTables, people, guidePages, canWrite, urls }: Props) {
  const [tables, setTables] = useState(initialTables)
  const [versions, setVersions] = useState<Record<number, number>>({})
  const [pages, setPages] = useState(guidePages)
  const [wide, setWide] = useState(false)
  const [dialog, setDialog] = useState<null | { kind: 'new' } | { kind: 'import'; target: Table | null }>(null)
  const [toast, setToast] = useState<Message | null>(null)
  const reading = useReading(chapters.map((chapter) => `chapitre-${chapter.id}`))
  const reorder = useReorder(
    chapters.map((chapter) => chapter.id),
    urls.reorderPages,
  )

  const notify = useCallback((message: string, undo?: () => void) => {
    setToast({ id: Date.now(), message, undo })
  }, [])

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

  // Seul qui écrit le Guide peut y répondre : la fenêtre ne s'allume que pour lui.
  const toWrite = canWrite ? chapters.filter((chapter) => !chapter.html).length : 0

  const replaceTable = (table: Table) => {
    setTables((previous) => previous.map((item) => (item.id === table.id ? table : item)))
    setVersions((previous) => ({ ...previous, [table.id]: (previous[table.id] ?? 0) + 1 }))
  }
  const jumpTo = (id: number) => setTimeout(() => document.getElementById(`tableau-${id}`)?.scrollIntoView({ behavior: 'smooth' }), 50)

  return (
    <>
      <Head title={section.title} />
      <PageHeader
        crumbs={[{ label: 'Le Guide des 4 Sources', href: urls.root }, ...(section.draft ? [{ label: 'Brouillons', href: urls.drafts }] : [])]}
        title={section.title}
        tags={section.draft && <Badge tone="yellow">Brouillon</Badge>}
        intro={
          (section.description || section.readers) && (
            <>
              {section.description && <p>{section.description}</p>}
              {section.readers && <p className="ui-muted ui-small">{section.readers}</p>}
            </>
          )
        }
        waiting={toWrite > 0 ? [toWrite === 1 ? '1 chapitre à écrire' : `${toWrite} chapitres à écrire`] : undefined}
        actions={
          canWrite && (
            <>
              {!section.draft && (
                <ActionButton
                  variant="ghost"
                  href={urls.unpublish}
                  method="patch"
                  confirm={{
                    title: `Dépublier la section « ${section.title} » ?`,
                    text: 'Elle sort du Guide mais garde ses chapitres et ses tableaux. Les Sourciers la retrouvent dans les brouillons et peuvent la republier.',
                    confirmLabel: 'Passer en brouillon',
                  }}
                >
                  Dépublier
                </ActionButton>
              )}
              <Button icon="pencil" href={urls.editSection}>
                Modifier la section
              </Button>
              <Button icon="plus" href={urls.newPage}>
                Ajouter un chapitre
              </Button>
              <Button variant="primary" icon={<Glyph d="M3 3h18v18H3zM3 9h18M3 15h18M9 3v18" size={18} />} onClick={() => setDialog({ kind: 'new' })}>
                Ajouter un tableau
              </Button>
            </>
          )
        }
      />

      <div className="ui-stack">
        {section.draft && (
          <Notice
            tone="todo"
            title="Section en brouillon"
            action={
              <ActionButton small href={urls.publish} method="patch">
                Publier la section
              </ActionButton>
            }
          >
            Elle n’est pas dans le Guide publié : seuls les Sourciers peuvent l’ouvrir et la modifier.
          </Notice>
        )}

        <div className={`ui-gd-layout${wide ? ' gt-wide' : ''}`}>
          <div className="ui-gd-read">
            {chapters.length === 0 && tables.length === 0 && (
              <Empty
                title="Une section encore vide"
                action={
                  canWrite && (
                    <Button icon="plus" href={urls.newPage}>
                      Ajouter un chapitre
                    </Button>
                  )
                }
              >
                Cette section n’a pas encore de chapitre ni de tableau.
              </Empty>
            )}
            {chapters.map((chapter) => (
              <article
                key={chapter.id}
                className="ui-gd-chap"
                id={`chapitre-${chapter.id}`}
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
                  <GuideText html={chapter.html} />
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
            <SectionMenu
              root={urls.root}
              section={{ title: section.title }}
              chapters={[
                ...chapters.map((chapter) => ({ id: chapter.id, number: chapter.number, title: chapter.title, url: `#chapitre-${chapter.id}`, empty: !chapter.html })),
                // Créés depuis une cellule d'un tableau, pas encore dans la page.
                ...sectionPages.map((page) => ({ id: page.id, title: page.title, url: page.url, empty: true })),
              ]}
              current={reading && `#${reading}`}
              reorder={canWrite && chapters.length > 1 ? reorder : undefined}
              newPage={canWrite ? urls.newPage : null}
              otherSections={otherSections}
            >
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
            </SectionMenu>
          )}
        </div>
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

      <Toast key={toast?.id} message={toast?.message ?? null} onUndo={toast?.undo} onClose={() => setToast(null)} duration={toast?.undo ? 8000 : 5000} />
    </>
  )
}
