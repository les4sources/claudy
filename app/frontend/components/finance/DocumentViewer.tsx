import { Empty } from '../ui'

// Une pièce affichée à côté de ce qu'on en a lu : on relit contre le document,
// pas de mémoire. Sans la colonne des vignettes, à la largeur de la page.
export function DocumentViewer({ url, viewer, name, short = false }: { url: string | null; viewer: 'pdf' | 'image' | null; name: string; short?: boolean }) {
  if (!url || !viewer) return <Empty>La pièce s’affichera ici, à côté des champs, pour les vérifier.</Empty>
  if (viewer === 'image') return <img className="ui-bk-doc-img" src={url} alt={`Aperçu de ${name}`} />
  return <iframe className={`ui-bk-doc${short ? ' is-short' : ''}`} src={`${url}#navpanes=0&view=FitH`} title={`Aperçu de ${name}`} />
}
