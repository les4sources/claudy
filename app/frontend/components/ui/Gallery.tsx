import { useState } from 'react'

import { Button } from './Button'
import { Dialog } from './Dialog'
import { Icon } from './Icon'
import { Notice } from './Notice'

// `video` : `url` est le film ; sans `thumbUrl`, sa première image sert de vignette.
export type Photo = { id: string | number; thumbUrl?: string | null; url: string; alt: string; caption?: string; video?: boolean }

const WORD = (photo: Photo) => (photo.video ? 'vidéo' : 'photo')

// Des photos et des vidéos en vignettes carrées ; un clic l'ouvre en grand dans
// une fenêtre, avec précédent / suivant. Le texte `alt` est obligatoire.
// `cover` : la première en grand, sur toute la largeur. `onRemove` : une croix
// sur chacune (à l'écran de demander confirmation).
export function Gallery({ photos, label, cover = false, onRemove }: { photos: Photo[]; label: string; cover?: boolean; onRemove?: (photo: Photo) => void }) {
  const [open, setOpen] = useState<number | null>(null)
  const current = open === null ? null : photos[open]
  return (
    <>
      <ul className={cover ? 'ui-gal is-cover' : 'ui-gal'} aria-label={label}>
        {photos.map((photo, index) => (
          <li key={photo.id}>
            <button type="button" className="ui-gal-i" onClick={() => setOpen(index)} aria-label={`${photo.video ? 'Lire la vidéo' : 'Agrandir'} : ${photo.alt}`}>
              {photo.video ? <VideoThumb photo={photo} /> : <img src={cover && index === 0 ? photo.url : (photo.thumbUrl ?? photo.url)} alt="" loading="lazy" />}
            </button>
            {onRemove && (
              <button type="button" className="ui-gal-x" aria-label={`Retirer : ${photo.alt}, ${WORD(photo)} ${index + 1}`} onClick={() => onRemove(photo)}>
                <Icon name="x" size={14} />
              </button>
            )}
          </li>
        ))}
      </ul>
      <Dialog
        open={current !== null}
        onClose={() => setOpen(null)}
        title={current?.caption ?? current?.alt ?? ''}
        over={current ? `${current.video ? 'Vidéo' : 'Photo'} ${(open ?? 0) + 1} sur ${photos.length}` : undefined}
        footer={
          photos.length > 1 && open !== null ? (
            <>
              <Button onClick={() => setOpen((open - 1 + photos.length) % photos.length)}>
                Précédent
              </Button>
              <Button onClick={() => setOpen((open + 1) % photos.length)}>
                Suivant
              </Button>
            </>
          ) : undefined
        }
      >
        {current && (current.video ? <Film key={current.id} photo={current} /> : <img className="ui-gal-big" src={current.url} alt={current.alt} />)}
      </Dialog>
    </>
  )
}

export function PlayBadge() {
  return (
    <span className="ui-gal-play">
      <Icon name="play" size={18} />
    </span>
  )
}

// La première image du film : `#t=0.1` la fait peindre par Safari.
function VideoThumb({ photo }: { photo: Photo }) {
  return (
    <>
      {photo.thumbUrl ? <img src={photo.thumbUrl} alt="" loading="lazy" /> : <video src={`${photo.url}#t=0.1`} preload="metadata" muted playsInline tabIndex={-1} />}
      <PlayBadge />
    </>
  )
}

// Certains films d'iPhone (HEVC) ne s'ouvrent pas dans tous les navigateurs.
function Film({ photo }: { photo: Photo }) {
  const [unreadable, setUnreadable] = useState(false)
  if (!unreadable) return <video className="ui-gal-big" src={photo.url} controls autoPlay playsInline aria-label={photo.alt} onError={() => setUnreadable(true)} />
  return (
    <Notice tone="todo">
      Ton navigateur ne sait pas lire cette vidéo. <a href={`${photo.url}${photo.url.includes('?') ? '&' : '?'}download=1`}>Télécharge-la</a> pour la regarder.
    </Notice>
  )
}
