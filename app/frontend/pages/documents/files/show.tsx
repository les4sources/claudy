// L'aperçu d'un fichier : le PDF dans la visionneuse du navigateur, la photo,
// la vidéo, le son ou le texte dans la page ; tout autre type se télécharge.
// Un document Markdown se lit mis en forme et se modifie sur place.
// Un document Word peut devenir un document Markdown (`ConvertButton`).
// À droite, ses détails et ses gestes. ← → passent au fichier voisin du dossier.
// Rendu par `Documents::FilesController#show` (`Documents::PageProps`).
import { Head, Link, router } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { Desk, downloadChoices, useDesk } from '../../../components/documents/Desk'
import { DocumentEditor } from '../../../components/documents/DocumentEditor'
import { FileIcon } from '../../../components/documents/icons'
import { PathCrumbs } from '../../../components/documents/PathCrumbs'
import type { DeskProps, FileRow, Item, MarkdownDocument } from '../../../components/documents/types'
import { GuideText } from '../../../components/guide/GuideText'
import { Button, Card, Facts, Icon, IconButton, Menu, PageHeader } from '../../../components/ui'

export type Props = DeskProps & {
  file: FileRow
  // Vide : pas d'aperçu pour ce type.
  viewer: 'pdf' | 'image' | 'video' | 'audio' | 'text' | 'markdown' | null
  rawUrl: string | null
  text: string | null
  markdown: MarkdownDocument | null
  // Un document qui vient d'être créé : l'éditeur est déjà ouvert.
  writing: boolean
  // Un document Word, que cette adresse transforme en Markdown.
  convertUrl: string | null
  facts: { type: string; folder: { label: string; url: string }; by: string; at: string; entry: { label: string; url: string } | null; originalName: string | null }
  previous: string | null
  following: string | null
}

export default function Show(props: Props) {
  const { file, rawUrl, markdown, canWrite, previous, following } = props
  // L'éditeur ouvert, pour ce fichier-là : passer au voisin le referme.
  const [writing, setWriting] = useState<number | null>(props.writing ? file.id : null)
  const editing = markdown !== null && canWrite && writing === file.id

  useEffect(() => {
    if (editing) return
    const arrows = (event: KeyboardEvent) => {
      if (event.defaultPrevented || event.altKey || event.metaKey || event.ctrlKey || document.querySelector('dialog[open]')) return
      if ((event.target as HTMLElement).closest('input, textarea, [contenteditable], video, audio, [role="menu"]')) return
      const url = event.key === 'ArrowLeft' ? previous : event.key === 'ArrowRight' ? following : null
      if (url) router.visit(url, { replace: true })
    }
    window.addEventListener('keydown', arrows)
    return () => window.removeEventListener('keydown', arrows)
  }, [previous, following, editing])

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
            {markdown && canWrite && !editing && (
              <Button variant="primary" icon="pencil" onClick={() => setWriting(file.id)}>
                Modifier
              </Button>
            )}
            {props.convertUrl && <ConvertButton key={file.id} url={props.convertUrl} />}
            {file.exports ? (
              <Menu label={`Télécharger ${file.name}`} items={downloadChoices(file)} button={canWrite ? 'secondary' : 'primary'}>
                <Icon name="download" />
                Télécharger
                <Icon name="down" size={16} />
              </Menu>
            ) : (
              <Button variant={props.convertUrl ? undefined : 'primary'} icon="download" href={file.downloadUrl}>
                Télécharger
              </Button>
            )}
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
      <div className={`ui-docs-viewer${editing ? ' is-writing' : ''}`}>
        {editing ? (
          <DocumentEditor document={markdown} onDone={() => setWriting(null)} />
        ) : (
          <div className={`ui-docs-stage${props.viewer ? ` ui-docs-stage-${props.viewer}` : ''}`}>
            <Preview {...props} />
          </div>
        )}
        {!editing && <Details file={file} facts={props.facts} markdown={markdown} />}
      </div>
    </Desk>
  )
}

// Le fichier Word d'origine reste dans les versions précédentes : pas de confirmation.
function ConvertButton({ url }: { url: string }) {
  const [busy, setBusy] = useState(false)
  return (
    <Button variant="primary" icon="pencil" disabled={busy} onClick={() => router.post(url, {}, { onStart: () => setBusy(true), onFinish: () => setBusy(false) })}>
      {busy ? 'Transformation…' : 'Transformer en Markdown'}
    </Button>
  )
}

function Preview({ file, viewer, rawUrl, text, markdown, convertUrl }: Props) {
  if (markdown && markdown.body.trim() === '') return <p className="ui-muted">Ce document est encore vide.</p>
  if (markdown) return <GuideText html={markdown.html} />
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
      <p className="ui-muted">
        {convertUrl ? 'Télécharge-le pour l’ouvrir, ou transforme-le en Markdown pour le lire et le modifier ici.' : 'Télécharge-le pour l’ouvrir.'}
      </p>
    </div>
  )
}

function Details({ file, facts, markdown }: Pick<Props, 'file' | 'facts' | 'markdown'>) {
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
            ...(facts.entry ? [{ label: 'Écriture', value: <Link href={facts.entry.url}>{facts.entry.label}</Link> }] : []),
            { label: 'Ajouté par', value: facts.by },
            { label: 'Le', value: facts.at },
            ...(markdown?.modified ? [{ label: 'Modifié le', value: markdown.modified }] : []),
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
      {markdown && markdown.versions.length > 0 && (
        <Card title="Versions précédentes">
          <ul className="ui-docs-versions">
            {markdown.versions.map((version) => (
              <li key={version.url}>
                <a href={version.url}>{version.label}</a>
              </li>
            ))}
          </ul>
        </Card>
      )}
    </aside>
  )
}
