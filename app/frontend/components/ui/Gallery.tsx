import { useState } from 'react'

import { Button } from './Button'
import { Dialog } from './Dialog'
import { Icon } from './Icon'

export type Photo = { id: string | number; thumbUrl: string; url: string; alt: string; caption?: string }

// Des photos en vignettes carrées ; un clic l'ouvre en grand dans une
// fenêtre, avec précédente / suivante. Le texte `alt` est obligatoire.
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
            <button type="button" className="ui-gal-i" onClick={() => setOpen(index)} aria-label={`Agrandir : ${photo.alt}`}>
              <img src={cover && index === 0 ? photo.url : photo.thumbUrl} alt="" loading="lazy" />
            </button>
            {onRemove && (
              <button type="button" className="ui-gal-x" aria-label={`Retirer : ${photo.alt}, photo ${index + 1}`} onClick={() => onRemove(photo)}>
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
        over={open !== null ? `Photo ${open + 1} sur ${photos.length}` : undefined}
        footer={
          photos.length > 1 && open !== null ? (
            <>
              <Button onClick={() => setOpen((open - 1 + photos.length) % photos.length)}>
                Précédente
              </Button>
              <Button onClick={() => setOpen((open + 1) % photos.length)}>
                Suivante
              </Button>
            </>
          ) : undefined
        }
      >
        {current && <img className="ui-gal-big" src={current.url} alt={current.alt} />}
      </Dialog>
    </>
  )
}
