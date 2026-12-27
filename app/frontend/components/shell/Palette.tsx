import { router } from '@inertiajs/react'
import { useEffect, useRef, useState, type KeyboardEvent } from 'react'

import { Avatar, Icon, Overlay, Status } from '../ui'
import { ShellLink } from './ShellLink'
import type { SearchItem, SearchResults } from './types'

// La palette ⌘K (redesign, Michael 2026-10-29) : un seul champ pour retrouver un
// séjour, une personne, un écran ou une page du Guide, et lancer les gestes
// fréquents. Elle ne sait rien des séjours : `SearchesController` lui rend des
// groupes de liens. ↑↓ choisit, ↵ ouvre, ⌘↵ ouvre dans un nouvel onglet.
export function Palette({ url, onClose }: { url: string; onClose: () => void }) {
  const [query, setQuery] = useState('')
  const [found, setFound] = useState<SearchResults | null>(null)
  const [failed, setFailed] = useState(false)
  const [at, setAt] = useState(0)
  const results = useRef<HTMLDivElement>(null)

  useEffect(() => {
    const request = new AbortController()
    const search = async () => {
      try {
        const address = new URL(url, window.location.origin)
        address.searchParams.set('q', query.trim())
        const response = await fetch(address, { headers: { Accept: 'application/json' }, signal: request.signal })
        if (!response.ok) throw new Error(`Recherche : ${response.status}`)
        setFound((await response.json()) as SearchResults)
        setFailed(false)
        setAt(0)
      } catch {
        if (!request.signal.aborted) setFailed(true)
      }
    }
    // Un court délai à la frappe, aucun à l'ouverture.
    const timer = setTimeout(search, query ? 140 : 0)
    return () => {
      clearTimeout(timer)
      request.abort()
    }
  }, [query, url])

  const groups = failed ? [] : (found?.groups ?? [])
  const items = groups.flatMap((group) => group.items)

  const go = (rank: number) => {
    const next = (rank + items.length) % items.length
    setAt(next)
    results.current?.querySelector(`#cmd-opt-${next}`)?.scrollIntoView?.({ block: 'nearest' })
  }

  const onKey = (event: KeyboardEvent) => {
    if (items.length === 0) return
    if (event.key === 'ArrowDown') go(at + 1)
    else if (event.key === 'ArrowUp') go(at - 1)
    else if (event.key === 'Enter') {
      if (event.metaKey || event.ctrlKey) window.open(items[at].url, '_blank', 'noopener')
      else {
        onClose()
        router.visit(items[at].url)
      }
    } else return
    event.preventDefault()
  }

  let rank = -1
  return (
    <Overlay className="ui-cmd" label="Chercher dans Claudy" onClose={onClose}>
      <div className="ui-cmd-box">
        <div className="ui-cmd-q">
          <Icon name="search" size={20} />
          <input
            type="search"
            data-autofocus=""
            role="combobox"
            aria-label="Chercher"
            aria-expanded="true"
            aria-controls="cmd-results"
            aria-autocomplete="list"
            aria-activedescendant={items.length > 0 ? `cmd-opt-${at}` : undefined}
            placeholder="Séjour, client, écran, page du Guide…"
            autoComplete="off"
            spellCheck={false}
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            onKeyDown={onKey}
          />
          <button type="button" className="ui-cmd-esc" aria-label="Fermer" onClick={onClose}>
            <span className="ui-hide-m">Échap</span>
            <span className="ui-cmd-esc-m">Fermer</span>
          </button>
        </div>
        <div ref={results} className="ui-cmd-r" id="cmd-results" role="listbox" aria-label="Résultats">
          {groups.map((group) => (
            <div key={group.label} role="group" aria-label={group.label}>
              <p className="ui-cmd-gl">{group.label}</p>
              {group.items.map((item) => {
                rank += 1
                return (
                  <ShellLink
                    key={`${item.url} ${rank}`}
                    id={`cmd-opt-${rank}`}
                    className="ui-cmd-i"
                    href={item.url}
                    role="option"
                    aria-selected={rank === at}
                    onClick={(event) => {
                      if (!event.metaKey && !event.ctrlKey) onClose()
                    }}
                  >
                    <Result item={item} />
                  </ShellLink>
                )
              })}
            </div>
          ))}
          {failed ? (
            <p className="ui-cmd-empty">La recherche ne répond pas : vérifie le réseau.</p>
          ) : (
            found?.empty && <p className="ui-cmd-empty">{found.empty}</p>
          )}
        </div>
        <div className="ui-cmd-f" aria-hidden="true">
          <span>
            <kbd>↑↓</kbd> choisir
          </span>
          <span>
            <kbd>↵</kbd> ouvrir
          </span>
          <span>
            <kbd>⌘↵</kbd> dans un nouvel onglet
          </span>
        </div>
      </div>
    </Overlay>
  )
}

function Result({ item }: { item: SearchItem }) {
  return (
    <>
      <span className="ui-cmd-ic">
        {item.person ? <Avatar person={item.person} small /> : item.icon && <Icon name={item.icon} size={18} />}
      </span>
      <span className="ui-cmd-t">
        <b>
          {item.label.map(([text, hit], index) => (hit ? <mark key={index}>{text}</mark> : text))}
          {item.number && <span className="ui-cmd-id"> · {item.number}</span>}
        </b>
        {item.hint && <small>{item.hint}</small>}
      </span>
      {item.status && <Status kind={item.status.kind} label={item.status.label} />}
    </>
  )
}
