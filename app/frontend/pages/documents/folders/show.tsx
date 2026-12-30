// DOCUMENTS (Michael, 2026-11-12) : la racine ou un dossier. À gauche l'arbre,
// à droite ce que contient celui qu'on regarde : ses dossiers en tuiles, puis
// ses fichiers en lignes. Les gestes sont dans `components/documents/Desk`.
// Rendu par `Documents::FoldersController` (`Documents::PageProps`).
import { Head, Link } from '@inertiajs/react'
import { useRef } from 'react'

import { Desk, downloadChoices, useDesk, useItemMenu, keyOf } from '../../../components/documents/Desk'
import { FolderTree } from '../../../components/documents/FolderTree'
import { Highlight } from '../../../components/documents/Highlight'
import { FileIcon, FolderIcon } from '../../../components/documents/icons'
import { PathCrumbs } from '../../../components/documents/PathCrumbs'
import { PickBox, useItemState } from '../../../components/documents/PickBox'
import type { DeskProps, FileRow, FolderRef, FolderTile, Item } from '../../../components/documents/types'
import { Button, FilterBar, Icon, IconButton, Menu, PageHeader, SearchFilter, Segmented } from '../../../components/ui'

type Sort = 'name' | 'recent' | 'size'

export type Props = DeskProps & {
  // Vide à la racine.
  folder: FolderRef | null
  summary: string
  folders: FolderTile[]
  files: (FileRow & { fresh: boolean })[]
  query: string
  // Une recherche porte sur TOUS les dossiers.
  searching: boolean
  sort: Sort
}

export default function Show(props: Props) {
  return (
    <Desk {...props} receives>
      <Head title={props.folder?.name ?? 'Documents'} />
      <Header folder={props.folder} summary={props.summary} />
      <div className="ui-docs-layout">
        <FolderTree />
        <Contents {...props} />
      </div>
    </Desk>
  )
}

function Header({ folder, summary }: Pick<Props, 'folder' | 'summary'>) {
  const { canWrite, ask } = useDesk()
  return (
    <PageHeader
      tags={folder && <PathCrumbs current={folder.name} />}
      title={folder?.name ?? 'Documents'}
      intro={<p>{summary}</p>}
      actions={
        canWrite && (
          <>
            {folder && (
              <Button variant="ghost" icon="pencil" onClick={() => ask({ what: 'rename', item: { ...folder, kind: 'folder' } })}>
                Renommer
              </Button>
            )}
            <Button icon="folder_plus" onClick={() => ask({ what: 'folder' })}>
              Nouveau dossier
            </Button>
            <WriteButton />
            <SendButton />
          </>
        )
      }
    />
  )
}

function WriteButton() {
  const { ask } = useDesk()
  return (
    <Button icon="file_plus" onClick={() => ask({ what: 'document' })}>
      Nouveau document
    </Button>
  )
}

function SendButton({ small = false }: { small?: boolean }) {
  const { send } = useDesk()
  const input = useRef<HTMLInputElement>(null)
  return (
    <>
      <Button variant={small ? 'secondary' : 'primary'} icon="upload" onClick={() => input.current?.click()}>
        {small ? 'Choisir sur mon ordinateur' : 'Envoyer des fichiers'}
      </Button>
      <input
        ref={input}
        type="file"
        multiple
        hidden
        aria-label="Fichiers à envoyer"
        onChange={(event) => {
          send(event.target.files)
          event.target.value = ''
        }}
      />
    </>
  )
}

function Contents({ folder, folders, files, query, searching, sort, maxSize }: Props) {
  const { canWrite, selected, toggle, urls } = useDesk()
  const items = files.map(fileItem)
  const all = items.length > 0 && items.every((item) => selected.has(keyOf(item)))

  const address = (key: Sort) => {
    const params = new URLSearchParams({ ...(query && { q: query }), ...(key !== 'name' && { tri: key }) }).toString()
    return `${folder?.url ?? urls.root}${params ? `?${params}` : ''}`
  }

  return (
    <section className="ui-docs-main" aria-label={folder ? `Contenu de ${folder.name}` : 'Documents'}>
      <FilterBar>
        <SearchFilter value={query} label="Chercher un document" placeholder="Chercher un document par son nom…" />
        <Segmented
          label="Trier"
          items={(
            [
              ['name', 'Nom'],
              ['recent', 'Récents'],
              ['size', 'Taille'],
            ] as const
          ).map(([key, label]) => ({ label, href: address(key), current: sort === key }))}
        />
      </FilterBar>

      {folders.length === 0 && files.length === 0 && (
        <div className="ui-docs-empty">
          <Icon name={searching ? 'search' : 'upload'} size={30} />
          {searching ? (
            <>
              <p className="ui-docs-empty-t">Aucun document ne s’appelle « {query} »</p>
              <p className="ui-muted">La recherche porte sur les noms des dossiers et des fichiers.</p>
            </>
          ) : canWrite ? (
            <>
              <p className="ui-docs-empty-t">Glisse des fichiers ici, ou écris un document</p>
              <p className="ui-muted">PDF, photos, tableurs : tout passe, jusqu’à {Math.round(maxSize / 1048576)} Mo par fichier.</p>
              <div className="ui-docs-empty-a">
                <SendButton small />
                <WriteButton />
              </div>
            </>
          ) : (
            <p className="ui-docs-empty-t">Rien ici pour l’instant</p>
          )}
        </div>
      )}

      {folders.length > 0 && (
        <>
          <h2 className="ui-docs-h">Dossiers</h2>
          <div className="ui-docs-folders">
            {folders.map((child) => (
              <Tile key={child.id} folder={child} query={searching ? query : ''} />
            ))}
          </div>
        </>
      )}

      {files.length > 0 && (
        <>
          <div className="ui-docs-files-h">
            <h2 className="ui-docs-h">Fichiers</h2>
            {canWrite && (
              <label className="ui-docs-all">
                <input type="checkbox" checked={all} onChange={(event) => toggle(items, event.target.checked)} />
                Tout choisir
              </label>
            )}
          </div>
          <div className="ui-docs-files" role="list">
            {files.map((file) => (
              <Line key={file.id} file={file} query={searching ? query : ''} />
            ))}
          </div>
        </>
      )}
    </section>
  )
}

const fileItem = ({ id, name, url }: FileRow): Item => ({ kind: 'file', id, name, url })

function Tile({ folder, query }: { folder: FolderTile; query: string }) {
  const { canWrite, drag, drop } = useDesk()
  const menu = useItemMenu()
  const item: Item = { kind: 'folder', id: folder.id, name: folder.name, url: folder.url }
  return (
    <div className={`ui-docs-folder${useItemState(item)}`} {...drag(item)} {...drop(folder)}>
      {canWrite && <PickBox item={item} />}
      <Link href={folder.url} className="ui-docs-folder-a" draggable={false}>
        <FolderIcon />
        <span className="ui-docs-folder-m">
          <span className="ui-docs-folder-t">
            <Highlight text={folder.name} query={query} />
          </span>
          <span className="ui-docs-folder-s">{folder.detail}</span>
        </span>
      </Link>
      {canWrite && <Menu label={`Actions sur ${folder.name}`} items={menu(item)} />}
    </div>
  )
}

function Line({ file, query }: { file: Props['files'][number]; query: string }) {
  const { canWrite, drag } = useDesk()
  const menu = useItemMenu()
  const item = fileItem(file)
  return (
    <div className={`ui-docs-row${file.fresh ? ' is-fresh' : ''}${useItemState(item)}`} role="listitem" {...drag(item)}>
      {canWrite && <PickBox item={item} />}
      <Link href={file.url} className="ui-docs-row-a" draggable={false}>
        <FileIcon icon={file.icon} />
        <span className="ui-row-m">
          <span className="ui-docs-row-t">
            <Highlight text={file.name} query={query} />
          </span>
          <span className="ui-row-s">{file.detail}</span>
        </span>
      </Link>
      <span className="ui-docs-row-size">{file.size}</span>
      {canWrite ? (
        <Menu label={`Actions sur ${file.name}`} items={menu(item, file)} />
      ) : file.exports ? (
        <Menu label={`Télécharger ${file.name}`} items={downloadChoices(file)}>
          <Icon name="download" />
        </Menu>
      ) : (
        <IconButton icon="download" label={`Télécharger ${file.name}`} onClick={() => window.location.assign(file.downloadUrl)} />
      )}
    </div>
  )
}
