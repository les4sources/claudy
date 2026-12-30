import { lazy, Suspense, useEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'

import { Icon } from '../ui'
import { gist } from './format'
import { Face } from './parts'
import { store, useStore, type Toasted } from './store'

const Window = lazy(() => import('./Window'))

// La messagerie interne (Michael, 2026-12-30), à la place de Slack : une bulle
// en bas à droite de tout Claudy, un toast quand un message attend, et la
// fenêtre qu'elle ouvre. Montée une seule fois par la coquille ; elle reste en
// place d'un écran à l'autre. Jamais d'email.
export function Messenger() {
  const { ready, nav, phone, waiting, murmur, toasts, note } = useStore()
  const { open } = nav
  const bubble = useRef<HTMLButtonElement>(null)
  const [visited, setVisited] = useState(false)
  if (open && !visited) setVisited(true)
  const calm = open && !phone && nav.size === 'wide'

  useEffect(() => store.connect(), [])
  useEffect(() => {
    const measure = () => store.setLayout(window.innerWidth)
    measure()
    window.addEventListener('resize', measure)
    return () => window.removeEventListener('resize', measure)
  }, [])
  useTitle(waiting)
  useAlone(open && (phone || calm))
  useKeyboard(open && phone)
  useBackButton(open && phone)

  // Rangée, la bulle reprend le focus.
  const was = useRef(open)
  useEffect(() => {
    if (was.current && !open) bubble.current?.focus({ preventScroll: true })
    was.current = open
  }, [open])

  const { host, choose } = useHost()
  if (!ready) return null
  const over = (
    <>
      <div className={`mg-toasts${open && !phone ? ' mg-up' : ''}`} role="status" aria-live="polite">
        {toasts.map((toast) => (
          <Toast key={toast.key} toast={toast} onOpen={() => choose(toast)} />
        ))}
      </div>
      <div role="status">{note && <Note key={note.n} text={note.text} undo={note.undo} />}</div>
    </>
  )
  return (
    <>
      {createPortal(
        <div className={`mg${phone ? ' mg-phone' : ''}${calm ? ' mg-calm' : ''}`}>
          {!open && (
            <button ref={bubble} type="button" className="mg-bubble" aria-label={`Ouvrir la messagerie${waiting ? `, ${waiting} à lire` : ''}`} onClick={store.open}>
              <Icon name="bubble" size={28} />
              {waiting > 0 ? <span className="mg-n">{waiting > 99 ? '99+' : waiting}</span> : murmur && <span className="mg-dotn" />}
            </button>
          )}
          {visited && (
            <Suspense fallback={null}>
              <Window />
            </Suspense>
          )}
          {!host && over}
        </div>,
        document.body,
      )}
      {host && createPortal(<div className={`mg${phone ? ' mg-phone' : ''}${calm ? ' mg-calm' : ''}`}>{over}</div>, host)}
    </>
  )
}

// Un toast par conversation. Il s'en va seul après huit secondes, sauf si on
// le survole ; au téléphone, on le pousse vers le haut.
function Toast({ toast, onOpen }: { toast: Toasted; onOpen: () => void }) {
  const { message, count, key } = toast
  const conv = store.convs.get(message.convId)
  const [held, setHeld] = useState(false)
  const from = useRef(0)
  useEffect(() => {
    if (held) return
    const timer = window.setTimeout(() => store.dropToast(key), 8000)
    return () => window.clearTimeout(timer)
  }, [held, key, message.id])
  if (!conv) return null
  const inThread = message.parentId !== null && !message.also
  const where = conv.kind === 'ping' ? (inThread ? 'dans un fil' : conv.people.length > 2 ? 'dans votre ping' : '') : `${message.forMe ? 'te mentionne dans' : inThread ? 'répond dans' : 'dans'} ${store.title(conv)}`
  return (
    <div
      className={`mg-toast${conv.kind !== 'ping' && message.forMe ? ' mg-me' : ''}`}
      onMouseEnter={() => setHeld(true)}
      onMouseLeave={() => setHeld(false)}
      onFocus={() => setHeld(true)}
      onBlur={() => setHeld(false)}
      onTouchStart={(event) => (from.current = event.touches[0].clientY)}
      onTouchEnd={(event) => from.current - event.changedTouches[0].clientY > 24 && store.dropToast(key)}
    >
      <Face person={store.person(message.by)} />
      <button type="button" className="mg-op" onClick={onOpen}>
        <b>{store.person(message.by).name}</b>{' '}
        <small>
          {where}
          {count > 1 && ` (${count} messages)`}
        </small>
      </button>
      <p>{gist(message)}</p>
      <button type="button" className="mg-x" aria-label="Fermer" onClick={() => store.dropToast(key)}>
        <Icon name="x" size={17} />
      </button>
    </div>
  )
}

function Note({ text, undo }: { text: string; undo?: () => void }) {
  useEffect(() => {
    const timer = window.setTimeout(store.hush, 4500)
    return () => window.clearTimeout(timer)
  }, [])
  return (
    <div className="mg-note">
      <span>{text}</span>
      {undo && (
        <button
          type="button"
          onClick={() => {
            store.hush()
            undo()
          }}
        >
          Annuler
        </button>
      )}
    </div>
  )
}

// Une fenêtre de Claudy ouverte (une fiche séjour) rend le reste de la page
// inerte : le toast se pose alors dedans, et l'ouvrir la ferme d'abord.
function useHost() {
  const [host, setHost] = useState<Element | null>(null)
  const pending = useRef<{ toast: Toasted; at: number } | null>(null)
  useEffect(() => {
    const look = () => setHost([...document.querySelectorAll('dialog[open]')].filter(isModal).pop() ?? null)
    look()
    const watch = new MutationObserver(look)
    watch.observe(document.body, { subtree: true, attributes: true, attributeFilter: ['open'] })
    return () => watch.disconnect()
  }, [])
  useEffect(() => {
    const waiting = pending.current
    if (host || !waiting) return
    pending.current = null
    if (Date.now() - waiting.at < 15000) store.openToast(waiting.toast)
  }, [host])
  const choose = (toast: Toasted) => {
    if (!host) return store.openToast(toast)
    pending.current = { toast, at: Date.now() }
    store.dropToast(toast.key)
    host.dispatchEvent(new Event('cancel', { cancelable: true }))
  }
  return { host, choose }
}

const isModal = (dialog: Element) => {
  try {
    return dialog.matches(':modal')
  } catch {
    return true
  }
}

// « (3) Agenda » dans l'onglet du navigateur, quel que soit l'écran.
function useTitle(count: number) {
  useEffect(() => {
    const write = () => {
      const wanted = `${count ? `(${count}) ` : ''}${document.title.replace(/^\(\d+\) /, '')}`
      if (document.title !== wanted) document.title = wanted
    }
    write()
    const watch = new MutationObserver(write)
    watch.observe(document.head, { childList: true, subtree: true, characterData: true })
    return () => watch.disconnect()
  }, [count])
}

// En grand ou au téléphone, le reste de Claudy ne défile plus et ne se prend
// plus au clavier.
function useAlone(alone: boolean) {
  useEffect(() => {
    const app = document.getElementById('app')
    if (!alone || !app) return
    const root = document.documentElement
    const bar = window.innerWidth - root.clientWidth
    app.inert = true
    root.classList.add('mg-lock')
    if (bar > 0) root.style.paddingRight = `${bar}px`
    return () => {
      app.inert = false
      root.classList.remove('mg-lock')
      root.style.paddingRight = ''
    }
  }, [alone])
}

// Le clavier du téléphone réduit la hauteur visible : l'éditeur reste au-dessus.
function useKeyboard(on: boolean) {
  useEffect(() => {
    const view = window.visualViewport
    if (!on || !view) return
    const root = document.documentElement
    const fit = () => {
      const up = view.height < window.innerHeight - 80 && view.scale === 1
      root.style.setProperty('--mg-h', up ? `${view.height}px` : '100%')
      root.style.setProperty('--mg-top', up ? `${view.offsetTop}px` : '0px')
      root.classList.toggle('mg-typing', up)
    }
    fit()
    view.addEventListener('resize', fit)
    view.addEventListener('scroll', fit)
    return () => {
      view.removeEventListener('resize', fit)
      view.removeEventListener('scroll', fit)
      root.style.removeProperty('--mg-h')
      root.style.removeProperty('--mg-top')
      root.classList.remove('mg-typing')
    }
  }, [on])
}

// Le bouton « retour » d'Android recule dans la messagerie, pas dans Claudy.
function useBackButton(on: boolean) {
  const { nav } = store
  const step = `${nav.pane}${nav.open}`
  useEffect(() => {
    const Watcher = (window as { CloseWatcher?: new () => { onclose: (() => void) | null; destroy: () => void } }).CloseWatcher
    if (!on || !Watcher) return
    const watcher = new Watcher()
    watcher.onclose = store.back
    return () => watcher.destroy()
  }, [on, step])
}
