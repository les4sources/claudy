import { useEffect, useLayoutEffect, useRef, useState } from 'react'

import { Icon } from '../ui'
import { when } from './format'
import { Tool } from './parts'
import { store } from './store'
import type { Message, MessageFile } from './types'

// Les fichiers d'un message, en grand, l'un après l'autre.
export function Lightbox({ message, index }: { message: Message; index: number }) {
  const strip = useRef<HTMLDivElement>(null)
  const [at, setAt] = useState(index)
  const { files } = message
  const file = files[at]
  const conv = store.convs.get(message.convId)
  const shown = useRef(index)
  shown.current = at
  // La fenêtre n'a de largeur qu'une fois ouverte ; un téléphone qu'on tourne en
  // change : dans les deux cas, on reste sur le fichier choisi.
  useLayoutEffect(() => {
    const element = strip.current!
    let width = 0
    const observer = new ResizeObserver(() => {
      if (element.clientWidth === width) return
      width = element.clientWidth
      element.scrollTo({ left: shown.current * width, behavior: 'instant' })
    })
    observer.observe(element)
    return () => observer.disconnect()
  }, [])
  const go = (to: number) => {
    const element = strip.current!
    element.scrollTo({ left: Math.max(0, Math.min(files.length - 1, to)) * element.clientWidth, behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' })
  }
  return (
    <div
      className="mg-lb"
      onKeyDown={(event) => {
        if (event.key === 'ArrowLeft') go(at - 1)
        if (event.key === 'ArrowRight') go(at + 1)
      }}
    >
      <header>
        <span>
          <b className="mg-cut">
            {file.name}
            {files.length > 1 && `, ${at + 1} sur ${files.length}`}
          </b>
          <small className="mg-cut">
            {store.person(message.by).name}
            {conv && conv.kind !== 'ping' && ` dans ${store.title(conv)}`}, {when(message.at)}
          </small>
        </span>
        <a className="mg-ib" href={typeof file.id === 'number' ? `${file.src}?download=1` : file.src} download={file.name} aria-label="Télécharger" title="Télécharger">
          <Icon name="download" />
        </a>
        <Tool icon="x" label="Fermer" onClick={() => store.show(null)} />
      </header>
      <div
        ref={strip}
        className="mg-lbs"
        onScroll={() => {
          const now = Math.round(strip.current!.scrollLeft / strip.current!.clientWidth)
          if (now === at || !files[now]) return
          setAt(now)
          strip.current!.querySelectorAll('video').forEach((video) => video.pause())
        }}
        onClick={(event) => {
          if ((event.target as HTMLElement).parentElement === strip.current) store.show(null)
        }}
      >
        {files.map((item, position) => (
          <Slide key={item.id} file={item} near={Math.abs(position - at) < 2} />
        ))}
      </div>
      {files.length > 1 && (
        <>
          <button type="button" className="mg-nav mg-l" aria-label="Précédent" onClick={() => go(at - 1)}>
            <Icon name="left" />
          </button>
          <button type="button" className="mg-nav mg-r" aria-label="Suivant" onClick={() => go(at + 1)}>
            <Icon name="right" />
          </button>
        </>
      )}
    </div>
  )
}

function Slide({ file, near }: { file: MessageFile; near: boolean }) {
  if (file.kind === 'pdf') return <div className="mg-pgs">{near && <Pdf file={file} />}</div>
  if (file.kind === 'image') return <div>{near && <img src={file.src} alt={file.name} />}</div>
  if (file.kind === 'video') return <div>{near && <video src={file.src} poster={file.preview ?? undefined} controls playsInline />}</div>
  return (
    <div>
      <NoPreview name={file.name} text="Pas d’aperçu pour ce type de fichier. Il se télécharge." />
    </div>
  )
}

const NoPreview = ({ name, text }: { name: string; text: string }) => (
  <div className="mg-void" style={{ color: '#fff' }}>
    <span style={{ display: 'grid', placeItems: 'center', marginBottom: 12 }}>
      <Icon name="file" size={44} />
    </span>
    <h3 style={{ color: '#fff' }}>{name}</h3>
    <p style={{ color: '#c1cacb' }}>{text}</p>
  </div>
)

// Toutes les pages, dessinées l'une après l'autre ; la première vient tout de
// suite de l'aperçu.
function Pdf({ file }: { file: MessageFile }) {
  const pages = useRef<HTMLDivElement>(null)
  const [state, setState] = useState<'reading' | 'done' | 'failed'>('reading')
  useEffect(() => {
    let gone = false
    let free = () => {}
    const read = async () => {
      const [{ openPdf, drawPage }, response] = await Promise.all([import('./pdf'), fetch(file.src)])
      if (!response.ok) throw new Error('Fichier introuvable')
      const pdf = await openPdf(await response.arrayBuffer())
      free = () => void pdf.loadingTask.destroy()
      if (gone) return free()
      const width = Math.min(780, pages.current!.clientWidth || 780) * Math.min(2, window.devicePixelRatio || 1)
      for (let number = 1; number <= pdf.numPages && !gone; number++) {
        const canvas = await drawPage(pdf, number, width)
        canvas.setAttribute('role', 'img')
        canvas.setAttribute('aria-label', `Page ${number}`)
        if (gone) return
        pages.current?.append(canvas)
        setState('done')
      }
    }
    read().catch(() => !gone && setState('failed'))
    return () => {
      gone = true
      free()
    }
  }, [file.src])
  return (
    <>
      {state === 'reading' && file.preview && <img src={file.preview} alt="Page 1" />}
      {state === 'failed' && (file.preview ? <img src={file.preview} alt="Page 1" /> : <NoPreview name={file.name} text="Ce PDF ne s’affiche pas ici. Il se télécharge." />)}
      <div ref={pages} />
    </>
  )
}
