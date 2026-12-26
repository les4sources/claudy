// FACTURATION : le virement que le client a signalé, le statut de la facture,
// la note comptable (de quoi l'établir), et la réassignation à un autre client.
import { useEffect, useState } from 'react'

import { Button, Disclosure, Notice, SearchableSelect, TextField, type SelectOption } from '../ui'
import { NoteBlock } from './NoteBlock'
import { Section } from './parts'
import { fetchJson, useGestures } from './sheet'
import type { Billing, Sheet } from './types'

export function BillingSection({ billing, stayId, editor }: { billing: Billing; stayId: number; editor: Sheet['editor'] }) {
  const { act } = useGestures()
  return (
    <Section title="Facturation" meta={billing.note.edited && <span className="ui-sd-meta">{billing.note.edited}</span>}>
      <div className="ui-sd-fields">
        {billing.transfer && (
          <Notice tone="todo">
            <p>{billing.transfer}</p>
          </Notice>
        )}
        {/* Le choix EST la validation. */}
        <SearchableSelect
          label="Statut de facturation"
          options={billing.status.options}
          value={billing.status.value}
          onChange={(value) => value !== billing.status.value && act(billing.status.url, 'patch', { stay: { invoice_status: value } })}
        />
        <div className="ui-field">
          <span className="ui-label">Note comptable</span>
          <NoteBlock
            note={billing.note}
            field="accounting_notes"
            label="Note comptable"
            placeholder="Infos pour la facture, date de facturation…"
            empty="Aucune note comptable. Cliquer pour en ajouter une."
            look="plain"
            editor={editor}
          />
        </div>
        <Disclosure summary="Réassigner le client…">
          <ReassignForm reassign={billing.reassign} stayId={stayId} />
        </Disclosure>
      </div>
    </Section>
  )
}

const MODES: SelectOption[] = [
  { value: 'existing', label: 'Client existant' },
  { value: 'new', label: 'Nouveau client' },
]

type Found = { id: number; name: string; email: string | null }

// Un vrai formulaire, qui quitte la fiche pour celle du client choisi.
function ReassignForm({ reassign, stayId }: { reassign: Billing['reassign']; stayId: number }) {
  const [mode, setMode] = useState<'existing' | 'new'>('existing')
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  return (
    <form action={reassign.url} method="post" className="ui-form">
      {token && <input type="hidden" name="authenticity_token" value={token} />}
      <input type="hidden" name="stay_ids[]" value={stayId} />
      <input type="hidden" name="mode" value={mode} />
      <SearchableSelect label="À quel client ?" options={MODES} value={mode} onChange={(value) => setMode(value as 'existing' | 'new')} required />
      {mode === 'existing' ? <CustomerSearch url={reassign.searchUrl} /> : <NewCustomer reassign={reassign} />}
      <div className="ui-form-act">
        <Button type="submit" small variant="primary">
          Assigner le séjour
        </Button>
      </div>
    </form>
  )
}

function CustomerSearch({ url }: { url: string }) {
  const [query, setQuery] = useState('')
  const [found, setFound] = useState<Found[] | null>(null)
  const [chosen, setChosen] = useState<Found | null>(null)

  useEffect(() => {
    const text = query.trim()
    if (chosen || text.length < 2) return setFound(null)
    let current = true
    const timer = setTimeout(async () => {
      try {
        const { body } = await fetchJson<Found[]>(`${url}?q=${encodeURIComponent(text)}`)
        if (current) setFound(body)
      } catch {
        if (current) setFound(null)
      }
    }, 200)
    return () => {
      current = false
      clearTimeout(timer)
    }
  }, [query, chosen, url])

  return (
    <div className="ui-field">
      <TextField
        label="Client"
        placeholder="Rechercher un client…"
        autoComplete="off"
        spellCheck={false}
        required
        value={query}
        onChange={(event) => {
          setChosen(null)
          setQuery(event.target.value)
        }}
      />
      <input type="hidden" name="target_id" value={chosen?.id ?? ''} />
      {found && (
        <ul className="ui-sd-found" aria-label="Clients trouvés">
          {found.length === 0 && <li className="ui-hint">Aucun client trouvé.</li>}
          {found.map((customer) => (
            <li key={customer.id}>
              <button
                type="button"
                onClick={() => {
                  setChosen(customer)
                  setQuery(customer.name)
                  setFound(null)
                }}
              >
                {customer.name} {customer.email && <small>{customer.email}</small>}
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}

const TYPES: SelectOption[] = [
  { value: 'individual', label: 'Particulier' },
  { value: 'organization', label: 'Organisation' },
]

function NewCustomer({ reassign }: { reassign: Billing['reassign'] }) {
  const [type, setType] = useState(reassign.group ? 'organization' : 'individual')
  return (
    <div className="ui-form-row">
      <TextField label="Prénom" name="new_customer[first_name]" defaultValue={reassign.firstName ?? ''} />
      <TextField label="Nom" name="new_customer[last_name]" defaultValue={reassign.lastName ?? ''} />
      <TextField label="Email (facultatif)" type="email" name="new_customer[email]" />
      <TextField label="Téléphone" name="new_customer[phone]" defaultValue={reassign.phone ?? ''} />
      <TextField label="Nom du groupe" name="new_customer[organization_name]" defaultValue={reassign.group ?? ''} />
      <SearchableSelect label="Type" name="new_customer[customer_type]" options={TYPES} value={type} onChange={setType} required />
      <input type="hidden" name="new_customer[language]" value="fr" />
    </div>
  )
}
