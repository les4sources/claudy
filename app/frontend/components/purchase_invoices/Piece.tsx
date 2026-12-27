import { useEffect, useState, type DragEvent } from 'react'

import { DocumentViewer } from '../finance/DocumentViewer'
import { Card, FileField } from '../ui'

export type PieceDocument = { name: string; format: string; viewer: 'pdf' | 'image' | null; url: string }

// La PIÈCE à côté des champs : on relit la saisie contre le document. Elle est
// déjà là (venue du mail), ou on la fait glisser depuis l'onglet d'à côté ; un
// fichier déposé s'affiche tout de suite, avant tout envoi.
export function Piece({ document, file, error, accept = 'application/pdf,image/*', label = 'Le PDF ou la photo de la facture', onFile }: { document: PieceDocument | null; file: File | null; error?: string; accept?: string; label?: string; onFile: (file: File | null) => void }) {
  const [over, setOver] = useState(false)
  const [preview, setPreview] = useState<string | null>(null)

  useEffect(() => {
    if (!file) return setPreview(null)
    const url = URL.createObjectURL(file)
    setPreview(url)
    return () => URL.revokeObjectURL(url)
  }, [file])

  const drop = (event: DragEvent) => {
    event.preventDefault()
    setOver(false)
    const dropped = event.dataTransfer.files[0]
    if (dropped) onFile(dropped)
  }

  return (
    <Card title="Pièce justificative">
      <div className="ui-stack">
        <div
          className={`ui-bk-drop${over ? ' is-over' : ''}`}
          onDragOver={(event) => {
            event.preventDefault()
            setOver(true)
          }}
          onDragLeave={() => setOver(false)}
          onDrop={drop}
        >
          <FileField
            label={document ? 'Remplacer la pièce' : label}
            accept={accept}
            error={error}
            hint={file ? `${file.name} partira avec la facture.` : document ? `${document.name} est déjà là. Glisse un autre fichier ici pour le remplacer.` : 'Glisse le fichier ici, ou choisis-le.'}
            onFiles={(files) => onFile(files[0] ?? null)}
          />
        </div>
        {file ? (
          <DocumentViewer url={preview} viewer={file.type.startsWith('image/') ? 'image' : 'pdf'} name={file.name} />
        ) : document && !document.viewer ? (
          <p className="ui-body">
            Pièce au format {document.format}, sans aperçu.{' '}
            <a href={document.url} target="_blank" rel="noopener">
              L’ouvrir
            </a>
          </p>
        ) : (
          <DocumentViewer url={document?.url ?? null} viewer={document?.viewer ?? null} name={document?.name ?? ''} />
        )}
      </div>
    </Card>
  )
}
