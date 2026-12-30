// Les fichiers d'un projet : ils vivent dans la section Documents, dans le
// dossier du projet.
import { Link } from '@inertiajs/react'

import { Icon } from '../ui'
import type { Linked, ProjectDocument } from './types'
import { authorName } from './words'

export function Documents({ documents, folder }: { documents: ProjectDocument[]; folder: Linked | null }) {
  if (documents.length === 0) return <p className="pj-none">Aucun document. Dépose le premier en bas de la page.</p>
  return (
    <section className="pj-sec" aria-label="Les documents">
      <ul className="pj-list">
        {documents.map((file) => (
          <li key={file.id}>
            <Link className="pj-row" href={file.url}>
              <Icon name="files" size={22} />
              <span className="pj-row-m">
                <strong>{file.name}</strong>
                <span className="pj-cut">{file.kind}</span>
              </span>
              <span className="pj-when">
                {authorName(file.who)}, {file.at}
              </span>
            </Link>
          </li>
        ))}
      </ul>
      {folder && (
        <p className="pj-foot">
          Ces fichiers sont aussi dans <Link href={folder.url}>Documents › {folder.name}</Link>, où tu peux les renommer et les ranger.
        </p>
      )}
    </section>
  )
}
