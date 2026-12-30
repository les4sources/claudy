import { useEffect, useLayoutEffect, useRef, type DragEvent, type PointerEvent, type TouchEvent } from 'react'

import { Main } from './Conversation'
import { ConversationList } from './ConversationList'
import { Modals } from './Dialogs'
import { EmojiPicker, MessageMenu, PopBox } from './Pop'
import { decorate, seasonOf } from './season'
import { Side } from './Side'
import { store, useStore } from './store'

// La fenêtre de la messagerie : une, deux ou trois colonnes selon la place.
// Chargée à la première ouverture (l'éditeur est lourd).
export default function Window() {
  const { nav, phone, cols, pop } = useStore()
  const frame = useRef<HTMLElement>(null)
  const sky = useRef<HTMLCanvasElement>(null)
  const cap = useRef<HTMLDivElement>(null)
  const { open, size } = nav
  const wide = !phone && size === 'wide'
  const touch = useTouch()

  // L'effet de saison, sur ordinateur, refait quand la fenêtre change de taille.
  const season = seasonOf(new Date())
  const fresh = useRef(true)
  useLayoutEffect(() => {
    if (!open || phone || !season) return
    const win = frame.current!
    const put = () => {
      stop()
      stop = decorate(season, win, sky.current!, cap.current!, wide, fresh.current)
      fresh.current = false
    }
    let stop = () => {}
    put()
    window.addEventListener('resize', put)
    return () => {
      stop()
      window.removeEventListener('resize', put)
    }
  }, [open, phone, wide, season])
  useEffect(() => {
    if (!open) fresh.current = true
  }, [open])

  useEffect(() => {
    if (!open) return
    const escape = (event: KeyboardEvent) => {
      if (event.key !== 'Escape' || event.defaultPrevented || store.modal || document.querySelector('dialog[open]')) return
      if (store.pop) return store.openPop(null)
      // Dans la petite fenêtre, Échap tapé ailleurs dans Claudy ne la concerne pas.
      if (!frame.current?.contains(document.activeElement) && !wide) return
      event.preventDefault()
      if (store.nav.side) store.toConv()
      else store.close()
    }
    document.addEventListener('keydown', escape)
    return () => document.removeEventListener('keydown', escape)
  }, [open, wide])

  return (
    <>
      <div className="mg-veil" aria-hidden="true" onClick={() => store.resize(window.innerWidth)} />
      {open && !phone && season && <canvas ref={sky} className="mg-sky" aria-hidden="true" />}
      {open && (
        <section ref={frame} className={`mg-win mg-${wide ? 'wide' : 'compact'}${nav.side ? ' mg-sided' : ''}`} aria-label="Messagerie" data-cols={cols} data-pane={nav.pane} {...touch} {...drop}>
          <ConversationList />
          <Main />
          <Side />
        </section>
      )}
      {open && !phone && season && <div ref={cap} className="mg-cap" aria-hidden="true" />}
      {pop && (
        <PopBox anchor={pop.anchor} onClose={() => store.openPop(null)}>
          {pop.kind === 'menu' ? (
            <MessageMenu id={pop.message} thread={!!pop.anchor.closest('[data-thread]')} />
          ) : (
            <EmojiPicker
              onPick={(emoji) => {
                store.openPop(null)
                pop.done(emoji)
              }}
            />
          )}
        </PopBox>
      )}
      <Modals />
    </>
  )
}

// Au doigt : un appui long ouvre les gestes d'un message, glisser vers la
// droite revient en arrière.
function useTouch() {
  const press = useRef({ timer: 0, x: 0, y: 0, row: null as Element | null, held: false })
  const swipe = useRef<{ x: number; y: number } | null>(null)
  const release = () => {
    window.clearTimeout(press.current.timer)
    press.current.row?.classList.remove('mg-press')
  }
  useEffect(() => release, [])
  return {
    onPointerDown: (event: PointerEvent) => {
      const target = event.target as HTMLElement
      const row = target.closest<HTMLElement>('[data-msg]')
      const now = press.current
      now.held = false
      if (!row || target.closest('.mg-cp') || (event.pointerType === 'mouse' && !store.phone)) return
      Object.assign(now, { x: event.clientX, y: event.clientY, row })
      row.classList.add('mg-press')
      now.timer = window.setTimeout(() => {
        release()
        now.held = true
        navigator.vibrate?.(12)
        store.show({ kind: 'sheet', message: Number(row.dataset.msg), thread: !!row.dataset.thread })
      }, 420)
    },
    onPointerMove: (event: PointerEvent) => {
      if (Math.hypot(event.clientX - press.current.x, event.clientY - press.current.y) > 9) release()
    },
    onPointerUp: release,
    onPointerCancel: release,
    // Le clic qui suit un appui long ne compte pas.
    onClickCapture: (event: { preventDefault: () => void; stopPropagation: () => void }) => {
      if (!press.current.held) return
      press.current.held = false
      event.preventDefault()
      event.stopPropagation()
    },
    onContextMenu: (event: { target: EventTarget; preventDefault: () => void }) => {
      if (store.phone && (event.target as HTMLElement).closest('.mg-msg')) event.preventDefault()
    },
    onTouchStart: (event: TouchEvent) => {
      const { clientX: x, clientY: y } = event.touches[0]
      swipe.current = (event.target as HTMLElement).closest('.mg-cp') ? null : { x, y }
    },
    onTouchEnd: (event: TouchEvent) => {
      // Le doigt se lève au-dessus de la feuille qui vient de s'ouvrir : sans
      // ceci, il en choisirait un geste.
      if (press.current.held) {
        press.current.held = false
        event.preventDefault()
      }
      const from = swipe.current
      swipe.current = null
      if (!from || !store.phone || store.modal) return
      const { clientX, clientY } = event.changedTouches[0]
      if (clientX - from.x > 90 && Math.abs(clientY - from.y) < 50) store.back()
    },
  }
}

// Un fichier déposé n'importe où dans une conversation ou un fil.
const zone = (event: DragEvent) => {
  const target = (event.target as HTMLElement).closest<HTMLElement>('[data-drop]')
  return target && event.dataTransfer.types.includes('Files') ? { key: target.dataset.drop!, box: target.querySelector('.mg-slot .mg-cp') } : null
}
const unmark = () => document.querySelectorAll('.mg-over').forEach((box) => box.classList.remove('mg-over'))
const drop = {
  onDragOver: (event: DragEvent) => {
    const at = zone(event)
    if (!at) return
    event.preventDefault()
    if (at.box?.classList.contains('mg-over')) return
    unmark()
    at.box?.classList.add('mg-over')
  },
  onDragLeave: (event: DragEvent) => {
    if (!event.currentTarget.contains(event.relatedTarget as Node | null)) unmark()
  },
  onDrop: (event: DragEvent) => {
    const at = zone(event)
    if (!at) return
    event.preventDefault()
    unmark()
    void store.addFiles(at.key, [...event.dataTransfer.files])
  },
}
