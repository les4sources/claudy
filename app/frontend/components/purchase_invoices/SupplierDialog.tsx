import { useState } from 'react'

import { Button, Dialog, Notice, TextField, type SelectOption } from '../ui'

export type SupplierDraft = { name: string | null; vatNumber: string | null; iban: string | null }

const EMPTY = { name: '', vatNumber: '', iban: '', email: '' }

// Créer un fournisseur sans quitter la facture qu'on encode : partir dans Tiers
// la ferait perdre. Pré-remplie avec ce que Claudy a lu dans la pièce reçue par
// mail. Un numéro de TVA déjà connu rend le fournisseur existant.
export function SupplierDialog({ open, onClose, url, draft, onCreated }: { open: boolean; onClose: () => void; url: string; draft: SupplierDraft | null; onCreated: (supplier: SelectOption) => void }) {
  const prefilled = Object.fromEntries(Object.entries(draft ?? {}).filter(([, value]) => value)) as Partial<typeof EMPTY>
  const [fields, setFields] = useState({ ...EMPTY, ...prefilled })
  const [problem, setProblem] = useState<string | null>(null)
  const [sending, setSending] = useState(false)
  const set = (patch: Partial<typeof EMPTY>) => setFields((before) => ({ ...before, ...patch }))

  const create = async () => {
    setSending(true)
    setProblem(null)
    try {
      const response = await fetch(url, {
        method: 'POST',
        credentials: 'same-origin',
        headers: {
          'Content-Type': 'application/json',
          Accept: 'application/json',
          'X-CSRF-Token': document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? '',
        },
        body: JSON.stringify({ third_party: { name: fields.name, vat_number: fields.vatNumber, iban: fields.iban, email: fields.email } }),
      })
      const data = (await response.json()) as { id: number; name: string; errors?: string[] }
      if (response.ok) onCreated({ value: String(data.id), label: data.name })
      else setProblem((data.errors ?? ['Le fournisseur n’a pas pu être créé.']).join(' · '))
    } catch {
      setProblem('Claudy ne répond pas, réessaie dans un instant.')
    } finally {
      setSending(false)
    }
  }

  return (
    <Dialog
      open={open}
      onClose={onClose}
      title="Nouveau fournisseur"
      footer={
        <>
          <Button onClick={onClose}>Annuler</Button>
          <Button variant="primary" loading={sending} disabled={fields.name.trim() === ''} onClick={create}>
            Créer le fournisseur
          </Button>
        </>
      }
    >
      <div className="ui-form">
        {problem && <Notice tone="no">{problem}</Notice>}
        {Object.keys(prefilled).length > 0 && <p className="ui-hint">Pré-rempli depuis la pièce reçue : relis avant d’enregistrer.</p>}
        <TextField label="Nom" required data-autofocus value={fields.name} autoComplete="off" onChange={(event) => set({ name: event.target.value })} />
        <div className="ui-form-row">
          <TextField label="N° de TVA" value={fields.vatNumber} placeholder="BE0123456789" autoComplete="off" onChange={(event) => set({ vatNumber: event.target.value })} />
          <TextField label="IBAN" value={fields.iban} placeholder="BE68 5390 0754 7034" autoComplete="off" onChange={(event) => set({ iban: event.target.value })} />
        </div>
        <TextField label="Email" type="email" value={fields.email} autoComplete="off" onChange={(event) => set({ email: event.target.value })} />
      </div>
    </Dialog>
  )
}
