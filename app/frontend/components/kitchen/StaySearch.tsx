// Choisir un séjour en cherchant ce qu'on a sous la main quand le client est au
// téléphone : son nom, son groupe, son email, son numéro (`Stays::Search`).
import { useEffect, useRef, useState } from 'react'

import { Button, TextField } from '../ui'
import { useMarkChanged } from '../ui/unsaved'
import type { StayChoice } from './types'

const MIN_LENGTH = 2

export function StaySearch({
  url,
  stay,
  onChange,
  error,
}: {
  url: string
  stay: StayChoice | null
  onChange: (stay: StayChoice | null) => void
  error?: string
}) {
  const markChanged = useMarkChanged()
  const [query, setQuery] = useState('')
  const [found, setFound] = useState<StayChoice[] | null>(null)
  const [broken, setBroken] = useState(false)
  // « Changer » ramène au champ, prêt à taper.
  const reopened = useRef(false)

  useEffect(() => {
    const text = query.trim()
    setBroken(false)
    if (text.length < MIN_LENGTH) return setFound(null)
    // Une réponse en retard ne remplace pas celle de la frappe suivante.
    const abort = new AbortController()
    const timer = window.setTimeout(async () => {
      try {
        const response = await fetch(`${url}?${new URLSearchParams({ q: text })}`, { headers: { Accept: 'application/json' }, signal: abort.signal })
        if (!response.ok) throw new Error(String(response.status))
        setFound(await response.json())
      } catch {
        if (abort.signal.aborted) return
        setFound(null)
        setBroken(true)
      }
    }, 250)
    return () => {
      window.clearTimeout(timer)
      abort.abort()
    }
  }, [query, url])

  const pick = (choice: StayChoice) => {
    markChanged()
    setQuery('')
    setFound(null)
    onChange(choice)
  }

  if (stay) {
    return (
      <div className="ui-field">
        <span className="ui-label">Séjour</span>
        <div className="ui-kt-stay">
          <span>
            <b>{stay.label}</b>
            <small>{details(stay)}</small>
          </span>
          <Button
            small
            onClick={() => {
              reopened.current = true
              onChange(null)
            }}
          >
            Changer
          </Button>
        </div>
      </div>
    )
  }

  return (
    <div>
      <TextField
        label="Séjour"
        type="search"
        placeholder="Nom, groupe, email ou téléphone…"
        autoComplete="off"
        spellCheck={false}
        autoFocus={reopened.current}
        value={query}
        error={error ?? (broken ? 'La recherche n’a pas répondu. Réessaie dans un instant.' : undefined)}
        onChange={(event) => setQuery(event.target.value)}
        // Entrée prend le premier séjour trouvé, sans envoyer le formulaire.
        onKeyDown={(event) => {
          if (event.key !== 'Enter') return
          event.preventDefault()
          if (found?.[0]) pick(found[0])
        }}
      />
      <div role="status">
        {found?.length === 0 && <p className="ui-hint">Aucun séjour trouvé.</p>}
        {found && found.length > 0 && <span className="ui-sr">{found.length} séjours trouvés</span>}
      </div>
      {found && found.length > 0 && (
        <ul className="ui-kt-found">
          {found.map((choice) => (
            <li key={choice.id}>
              <button type="button" onClick={() => pick(choice)}>
                {choice.label}
                <small>{details(choice)}</small>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}

const details = (stay: StayChoice) => [stay.group, stay.contact].filter(Boolean).join(' · ')
