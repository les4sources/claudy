import { useState } from 'react'

import { Dialog } from './Dialog'

export type Photo = { id: string | number; thumbUrl: string; url: string; alt: string; caption?: string }

// Des photos en vignettes carrées ; un clic l'ouvre en grand dans une
// fenêtre, avec précédente / suivante. Le texte `alt` est obligatoire.
export function Gallery({ photos, label }: { photos: Photo[]; label: string }) {
  const [open, setOpen] = useState<number | null>(null)
  const current = open === null ? null : photos[open]
  return (
    <>
      <ul className="ui-gal" aria-label={label}>
        {photos.map((photo, index) => (
          <li key={photo.id}>
            <button type="button" className="ui-gal-i" onClick={() => setOpen(index)} aria-label={`Agrandir : ${photo.alt}`}>
              <img src={photo.thumbUrl} alt="" loading="lazy" />
            </button>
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
              <button type="button" className="ui-btn" onClick={() => setOpen((open - 1 + photos.length) % photos.length)}>
                Précédente
              </button>
              <button type="button" className="ui-btn" onClick={() => setOpen((open + 1) % photos.length)}>
                Suivante
              </button>
            </>
          ) : undefined
        }
      >
        {current && <img className="ui-gal-big" src={current.url} alt={current.alt} />}
      </Dialog>
    </>
  )
}
