import { defineConfig } from 'vite'
import ViteRails from 'vite-plugin-rails'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [
    // Écrans React de la nouvelle interface (Inertia, 2026-12-15) : seuls les
    // fichiers .tsx / .jsx passent par le plugin (JSX + Fast Refresh en dev).
    // Les contrôleurs Stimulus (.js) ne sont pas touchés. Voir
    // docs/ecrans-react.md.
    react({ include: /\.[jt]sx$/ }),
    ViteRails({
      fullReload: {
        additionalPaths: [
          'config/routes.rb',
          'app/views/**/*',
          'app/components/**/*',
          // Les helpers et décorateurs ÉMETTENT des classes Tailwind (badges,
          // teintes de ligne, icônes de composition). Sans eux dans la liste
          // surveillée, une classe ajoutée là n'était pas re-scannée en dev :
          // le style manquait au navigateur alors que le code était juste, et
          // seul un redémarrage de `bin/vite dev` le faisait apparaître. La
          // config Tailwind, elle, les couvrait déjà (`./app/**/*.rb`) — donc
          // la production n'a jamais été affectée, uniquement le dev.
          'app/helpers/**/*',
          'app/decorators/**/*',
          'config/locales/**/*.yml',
        ],
      },
    })
  ],
  resolve: {
    // Une seule copie de ProseMirror dans le bundle (2026-12-17) : quand yarn
    // en installait deux (`prosemirror-model` 1.25.7 et 1.25.12), l'éditeur
    // du Guide n'allait plus à la ligne et ne faisait plus de listes. Le test
    // `utils/guide_editor.test.ts` (sans cette option) signale un
    // `yarn.lock` qui se dédouble à nouveau : `npx yarn-deduplicate
    // --packages prosemirror-model prosemirror-transform yarn.lock`.
    dedupe: [
      'prosemirror-model',
      'prosemirror-transform',
      'prosemirror-state',
      'prosemirror-view',
    ],
  },
  server: {
    port: 3000,
    hmr: {
      host: 'localhost',
    },
  },
})
