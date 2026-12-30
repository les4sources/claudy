// La section Documents, telle que `Documents::PageProps` (Ruby) l'envoie.
export type FolderRef = { id: number; name: string; url: string }

export type FolderNode = FolderRef & { count: number; children: FolderNode[] }

export type FolderTile = FolderRef & { detail: string }

export type FileRow = {
  id: number
  name: string
  url: string
  downloadUrl: string
  // Un document Markdown se télécharge aussi en PDF et en ODT.
  exports?: { pdf: string; odt: string } | null
  icon: { kind: string; badge: string; thumb: string | null }
  kindLabel: string
  size: string
  detail: string
}

// Ce que chaque écran de la section reçoit.
export type DeskProps = {
  // Le chemin jusqu'au dossier ouvert, lui compris ; vide à la racine.
  path: FolderRef[]
  tree: { nodes: FolderNode[]; rootCount: number; trashCount: number }
  maxSize: number
  canWrite: boolean
  urls: { root: string; trash: string; folders: string; upload: string; write: string; move: string; throw: string }
}

// Un élément qu'on coche, qu'on glisse, qu'on renomme.
export type Item = { kind: 'folder' | 'file'; id: number; name: string; url: string }

// Un document Markdown : `html` pour le lire, `body` et `base` pour l'écrire.
export type MarkdownDocument = {
  html: string
  body: string
  base: number
  submitUrl: string
  imagesUrl: string
  // Vide tant que personne ne l'a modifié dans Claudy.
  modified: string | null
  versions: { label: string; url: string }[]
}
