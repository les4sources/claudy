// « Ajouter un tableau » : un titre, puis partir de zéro (trois colonnes
// pour commencer) ou d'un fichier.
import { useState } from 'react'

import { Dialog } from '../ui'
import { api } from './api'
import { newColumn } from './columns'
import type { Table } from './types'

export function NewTableDialog({
  url,
  onClose,
  onCreated,
  onFromFile,
}: {
  url: string
  onClose: () => void
  onCreated: (table: Table) => void
  onFromFile: () => void
}) {
  const [title, setTitle] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const create = async () => {
    if (!title.trim()) return setError('Donne un titre au tableau.')
    setBusy(true)
    try {
      onCreated(
        await api<Table>(url, 'POST', {
          title: title.trim(),
          description: '',
          frozen_columns: 1,
          columns: [newColumn('Nom'), newColumn('Qui', 'person'), newColumn('Notes', 'long')],
        }),
      )
    } catch (failure) {
      setError((failure as Error).message)
      setBusy(false)
    }
  }
  return (
    <Dialog open title="Ajouter un tableau" onClose={onClose}>
      <form
        className="gt-modal-b"
        onSubmit={(event) => {
          event.preventDefault()
          create()
        }}
      >
        <label className="gt-fl">
          <span className="gt-fl-l">Titre du tableau</span>
          <input className="ui-input" value={title} data-autofocus placeholder="Par exemple : Contacts des fournisseurs" onChange={(event) => setTitle(event.target.value)} />
        </label>
        {error && (
          <p className="gt-error" role="alert">
            {error}
          </p>
        )}
        <div className="gt-choices">
          <button type="submit" className="gt-choice" disabled={busy}>
            <b>Partir de zéro</b>
            <span>Trois colonnes pour commencer : Nom, Qui, Notes. Tu en ajoutes autant que tu veux.</span>
          </button>
          <button type="button" className="gt-choice" onClick={onFromFile}>
            <b>Depuis un fichier</b>
            <span>Excel (.xlsx), LibreOffice (.ods) ou CSV : les colonnes et les lignes sont reprises.</span>
          </button>
        </div>
      </form>
    </Dialog>
  )
}
