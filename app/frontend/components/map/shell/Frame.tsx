import { createElement } from 'react'

// Un morceau de la carte que Rails remplit encore (Turbo Frame). Turbo est coupé
// sur les écrans React (`data-turbo="false"` sur <body>) : on le rallume ici.
// React ne pose que l'élément, jamais son contenu.
export function Frame({ id, src, lazy = false }: { id: string; src?: string; lazy?: boolean }) {
  return (
    <div className="ui-map-frame" data-turbo="true">
      {createElement('turbo-frame', { id, src, ...(lazy && { loading: 'lazy' }) })}
    </div>
  )
}
