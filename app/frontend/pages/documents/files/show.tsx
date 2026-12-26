// L'aperçu d'un fichier : le PDF dans la visionneuse du navigateur, la photo,
// la vidéo, le son ou le texte dans la page ; tout autre type se télécharge.
// À droite, ses détails et ses gestes. ← → passent au fichier voisin du dossier.
// Rendu par `Documents::FilesController#show` (`Documents::PageProps`).
import { Head, Link, router } from '@inertiajs/react'
import { useEffect } from 'react'

import { Desk, useDesk } from '../../../components/documents/Desk'
import { FileIcon } from '../../../components/documents/icons'
import { PathCrumbs } from '../../../components/documents/PathCrumbs'
import type { DeskProps, FileRow, Item } from '../../../components/documents/types'
import { Button, Card, Facts, IconButton, PageHeader } from '../../../components/ui'

export type Props = DeskProps & {
  file: FileRow
  // Vide : pas d'aperçu pour ce type.
  viewer: 'pdf' | 'image' | 'video' | 'audio' | 'text' | null
  rawUrl: string | null
  text: string | null
  facts: { type: string; folder: { label: string; url: string }; by: string; at: string; originalName: string | null }
  previous: string | null
  following: string | null
}

export default function Show(props: Props) {
  const { file, rawUrl, previous, following } = props

  useEffect(() => {
    const arrows = (event: KeyboardEvent) => {
      if (event.defaultPrevented || event.altKey || event.metaKey || event.ctrlKey || document.querySelector('dialog[open]')) return
      if ((event.target as HTMLElement).closest('input, textarea, [contenteditable], video, audio, [role="menu"]')) return
      const url = event.key === 'ArrowLeft' ? previous : event.key === 'ArrowRight' ? following : null
      if (url) router.visit(url, { replace: true })
    }
    window.addEventListener('keydown', arrows)
    return () => window.removeEventListener('keydown', arrows)
  }, [previous, following])

  return (
    <Desk {...props}>
      <Head title={file.name} />
      <PageHeader
        tags={<PathCrumbs current={file.name} inside />}
        title={file.name}
        intro={
          <p>
            {file.detail} · {file.size}
          </p>
        }
        actions={
          <>
            <Button variant="primary" icon="download" href={file.downloadUrl}>
              Télécharger
            </Button>
            {rawUrl && (
              <Button external href={rawUrl}>
                Ouvrir à part
              </Button>
            )}
            <span className="ui-docs-nav">
              <IconButton outlined icon="left" label="Fichier précédent (←)" disabled={!previous} onClick={() => previous && router.visit(previous, { replace: true })} />
              <IconButton outlined icon="right" label="Fichier suivant (→)" disabled={!following} onClick={() => following && router.visit(following, { replace: true })} />
            </span>
          </>
        }
      />
      <div className="ui-docs-viewer">
        <div className={`ui-docs-stage${props.viewer ? ` ui-docs-stage-${props.viewer}` : ''}`}>
          <Preview {...props} />
        </div>
        <Details file={file} facts={props.facts} />
      </div>
    </Desk>
  )
}

function Preview({ file, viewer, rawUrl, text }: Props) {
  if (viewer === 'text') return <pre className="ui-docs-text">{text}</pre>
  if (viewer === 'pdf') return <iframe className="ui-docs-pdf" src={`${rawUrl}#view=FitH&navpanes=0`} title={`Aperçu de ${file.name}`} />
  if (viewer === 'image') return <img className="ui-docs-img" src={rawUrl ?? undefined} alt={file.name} />
  if (viewer === 'video') return <video className="ui-docs-video" src={rawUrl ?? undefined} controls preload="metadata" />
  if (viewer === 'audio') {
    return (
      <div className="ui-docs-audio">
        <FileIcon icon={file.icon} size="l" />
        <audio src={rawUrl ?? undefined} controls preload="metadata" />
      </div>
    )
  }
  return (
    <div className="ui-docs-nopv">
      <FileIcon icon={file.icon} size="l" />
      <p className="ui-docs-empty-t">Pas d’aperçu pour ce type de fichier</p>
      <p className="ui-muted">Télécharge-le pour l’ouvrir.</p>
    </div>
  )
}

function Details({ file, facts }: Pick<Props, 'file' | 'facts'>) {
  const { canWrite, ask, throwAway } = useDesk()
  const item: Item = { kind: 'file', id: file.id, name: file.name, url: file.url }
  return (
    <aside className="ui-docs-info">
      <Card title="Détails">
        <Facts
          items={[
            { label: 'Type', value: facts.type },
            { label: 'Taille', value: file.size },
            { label: 'Dossier', value: <Link href={facts.folder.url}>{facts.folder.label}</Link> },
            { label: 'Ajouté par', value: facts.by },
            { label: 'Le', value: facts.at },
            ...(facts.originalName ? [{ label: 'Nom d’origine', value: facts.originalName }] : []),
          ]}
        />
        {canWrite && (
          <div className="ui-docs-info-a">
            <Button small icon="pencil" onClick={() => ask({ what: 'rename', item })}>
              Renommer
            </Button>
            <Button small icon="folder_move" onClick={() => ask({ what: 'move', items: [item] })}>
              Déplacer
            </Button>
            <Button small icon="trash" onClick={() => throwAway([item])}>
              Corbeille
            </Button>
          </div>
        )}
      </Card>
    </aside>
  )
}
