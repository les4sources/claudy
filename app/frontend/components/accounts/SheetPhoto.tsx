export type Photo = { url: string; filename: string; image: boolean }

// La photo de la fiche papier, la pièce qu'on recopie. L'original, borné par le
// CSS ; un clic l'ouvre à côté.
export function SheetPhoto({ photo, large = false }: { photo: Photo; large?: boolean }) {
  return (
    <a className={`ui-ps-photo${large ? ' is-large' : ''}`} href={photo.url} target="_blank" rel="noopener">
      {photo.image && <img src={photo.url} alt="Photo de la fiche papier" />}
      <span>{photo.filename}</span>
    </a>
  )
}
