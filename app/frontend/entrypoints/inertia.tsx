// Point d'entrée des écrans React de la nouvelle interface (Inertia, 2026-12-15).
//
// Chargé EN PLUS de `application.js` (Turbo, Stimulus, CSS du design system),
// seulement sur les pages qu'un contrôleur Rails rend avec `render inertia:`.
// La règle complète est dans docs/ecrans-react.md.
import { createInertiaApp } from '@inertiajs/react'
import type { ComponentType } from 'react'

import { PageFrame } from '../components/ui/PageFrame'
import { installHistoryGuard } from '../utils/history_guard'
import { guardTurboHistory } from '../utils/inertia_turbo'

type PageModule = { default: ComponentType<any> }

// Une page = un fichier de `app/frontend/pages/`, nommé comme la vue Rails
// qu'elle remplace : `react_example/show` → pages/react_example/show.tsx.
// Les tests (*.test.tsx) et les écrans publics (entrypoints/retreat.tsx)
// restent hors du bundle.
const pages = import.meta.glob<PageModule>(['../pages/**/*.tsx', '!../pages/public/**', '!../pages/**/*.test.tsx'], { eager: true })

export function resolvePage(name: string): PageModule {
  const page = pages[`../pages/${name}.tsx`]
  if (!page) {
    throw new Error(`Écran React introuvable : app/frontend/pages/${name}.tsx`)
  }
  return page
}

// Avant Inertia, et dans cet ordre : une saisie en cours retient tout le reste.
installHistoryGuard()
guardTurboHistory()

createInertiaApp({
  resolve: resolvePage,
  // Cadre commun : les messages flash au-dessus de chaque page.
  layout: () => PageFrame,
  strictMode: true,
  // Barre de progression aux couleurs de la nouvelle interface (teal).
  progress: { color: '#0b6e69', delay: 250 },
})
