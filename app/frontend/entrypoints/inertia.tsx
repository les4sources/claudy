// Point d'entrée de Claudy (Inertia, 2026-12-15 ; toute l'app depuis le
// 2026-12-27) : la coquille et tous les écrans qu'un contrôleur Rails rend avec
// `render inertia:`. Les pages publiques, le portail et l'impression ont leurs
// propres points d'entrée. La règle complète est dans docs/ecrans-react.md.
import '@37signals/lexxy'
import '../stylesheets/application.css'
import '../utils/pwa'

import { createInertiaApp } from '@inertiajs/react'
import * as ActiveStorage from '@rails/activestorage'
import type { ComponentType } from 'react'

import { Shell } from '../components/shell/Shell'
import { fullLoadWhenNotInertia } from '../utils/full_load'
import { installHistoryGuard } from '../utils/history_guard'
import { startLexxyFrench } from '../utils/lexxy_french'
import { keepOfflineCopies } from '../utils/offline_copies'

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

// L'éditeur de texte riche (Lexxy, issue #312) et l'envoi de ses pièces jointes.
startLexxyFrench()
ActiveStorage.start()

// Avant Inertia : une saisie en cours retient les boutons Retour / Suivant.
installHistoryGuard()
fullLoadWhenNotInertia()
keepOfflineCopies()

createInertiaApp({
  resolve: resolvePage,
  title: (title) => (title && title !== 'Claudy' ? `${title} · Claudy` : 'Claudy'),
  // La coquille : elle reste en place d'un écran à l'autre.
  layout: () => Shell,
  strictMode: true,
  // Barre de progression aux couleurs de la nouvelle interface (teal).
  progress: { color: '#0b6e69', delay: 250 },
})
