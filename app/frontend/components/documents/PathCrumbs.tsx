// Le chemin jusqu'à l'élément qu'on regarde. Chaque étape est aussi un endroit
// où déposer : remonter un fichier d'un niveau, ou à la racine.
import { Link } from '@inertiajs/react'

import { useDesk } from './Desk'

// `inside` : ce qu'on regarde est DANS le dossier ouvert (un fichier), pas lui.
export function PathCrumbs({ current, inside = false }: { current: string; inside?: boolean }) {
  const { path, urls, drop } = useDesk()
  const steps = [{ id: null, name: 'Documents', url: urls.root }, ...(inside ? path : path.slice(0, -1))]
  return (
    <nav aria-label="Fil d’Ariane">
      <ol className="ui-crumbs">
        {steps.map((step) => (
          <li key={step.id ?? 'root'}>
            <Link href={step.url} {...drop(step)}>
              {step.name}
            </Link>
          </li>
        ))}
        <li>
          <span aria-current="page">{current}</span>
        </li>
      </ol>
    </nav>
  )
}
