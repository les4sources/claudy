# Écrans React de la nouvelle interface

Décision de Michael (2026-12-15) : **les nouveaux écrans de la nouvelle interface
s'écrivent en React**. Les écrans existants (Slim + Turbo + Stimulus) ne sont pas
réécrits ; les deux mondes cohabitent.

## La stack

| Côté | Outil | Rôle |
| --- | --- | --- |
| Rails | `inertia_rails` 3.x | Un contrôleur Rails classique rend une page React avec ses données : `render inertia: { … }`. Pas d'API à écrire. |
| Navigateur | `@inertiajs/react` 3, React 19 | Monte la page, fait les visites suivantes en JSON (liens, formulaires) sans recharger la page. |
| Langage | TypeScript (`tsconfig.json`, mode strict) | Props typées ; `yarn typecheck`. |
| Build | Vite (déjà là, `vite_rails`) + `@vitejs/plugin-react` | JSX et Fast Refresh en dev. Point d'entrée : `app/frontend/entrypoints/inertia.tsx`. |
| Style | Tailwind + les classes `.ui-*` du design system v2 | Les mêmes que les vues Slim (`stylesheets/ui_v2.css`), via `app/frontend/components/ui`. |
| Tests | RSpec (request specs) + Vitest / Testing Library | Côté Rails : composant et props. Côté React : rendu et interactions. |

Authentification (Devise), rôles d'accès (`access_section`), cloisonnement des
porteurs, PaperTrail, flash et validations restent côté Rails, comme partout.

## Ajouter un écran React, pas à pas

Exemple complet à recopier : `ReactExampleController` + `app/frontend/pages/react_example/show.tsx`
(route `/exemple-react`, réservée aux Sourciers).

1. **Route** dans `config/routes.rb`, comme d'habitude.
2. **Contrôleur** qui hérite de `InertiaController` (et non de `BaseController`) :

   ```ruby
   class SeasonsController < InertiaController
     access_section :calendar   # comme tout contrôleur ; sans elle = Sourciers seulement

     def index
       render inertia: {
         seasons: Season.order(:starts_on).map { |s| { id: s.id, name: s.name, starts_on: s.starts_on } }
       }
     end
   end
   ```

   - Le composant est déduit : `seasons/index` → `app/frontend/pages/seasons/index.tsx`.
     Pour un autre nom : `render inertia: "seasons/board", props: { … }`.
   - **Ruby écrit en snake_case, la page lit en camelCase** (`starts_on` → `startsOn`),
     données partagées comprises (`config/initializers/inertia_rails.rb`).
   - N'envoyer que ce que la page affiche : des hashes construits à la main
     (ou un petit objet dans `app/services/`), jamais `record.as_json` entier.
   - Les libellés et formats (dates, montants, statuts) se calculent côté Rails
     avec les helpers existants, comme `command_stay_line` dans l'exemple.
3. **Page** dans `app/frontend/pages/<controller_path>/<action>.tsx` : un
   composant par défaut, et rien d'autre d'exporté que lui et ses types (sinon le
   Fast Refresh recharge toute la page). Les fonctions utilitaires vont dans un
   fichier voisin (`phrase.ts` dans l'exemple).

   ```tsx
   import { Head } from '@inertiajs/react'
   import { Card, PageHeader } from '../../components/ui'

   type Props = { seasons: { id: number; name: string; startsOn: string }[] }

   export default function Index({ seasons }: Props) {
     return (
       <>
         <Head title="Saisons" />
         <PageHeader over="Accueil" title="Saisons" />
         <Card title="Saisons">…</Card>
       </>
     )
   }
   ```
4. **Tests** :
   - `spec/requests/<écran>_spec.rb` : `expect_inertia.to render_component("seasons/index")`,
     `expect_inertia.to have_props(…)`, `inertia.props[:seasons]` (clés en
     camelCase, en chaînes), droits d'accès.
   - `app/frontend/pages/<…>/<action>.test.tsx` : `renderPage(Index, props)`
     (`app/frontend/test/render_page.tsx`) puis Testing Library.
5. **Navigation** : ajouter l'entrée dans `InterfaceHelper#interface_nav_groups`
   si l'écran doit apparaître dans la barre latérale.

## Règles

- **Nouvelle interface seulement.** Un écran React s'affiche toujours dans la
  coquille v2 (barre latérale, palette ⌘K), même pour qui est resté sur
  l'ancienne interface (`InterfaceHelper#new_interface?`).
- **Design system v2** : réutiliser `app/frontend/components/ui` (PageHeader,
  Card, Rows/Row, Status, Icon), qui posent les mêmes classes `.ui-*` que les vues
  Slim. Un nouveau composant commun va là, pas dans une page. Pictogrammes et
  formes de statut sont des copies exactes d'`InterfaceHelper::ICONS` /
  `STATUS_SHAPES` : copier la ligne Ruby dans `components/ui/glyphs.ts`
  (`spec/frontend/design_system_parity_spec.rb` vérifie l'égalité).
- **Tutoiement** et textes en français, comme partout dans Claudy.
- **Listes déroulantes cherchables** : la règle de Claudy vaut aussi en React
  (jamais de `<select>` nu) ; le premier écran qui en a besoin crée le composant
  commun dans `components/ui`.
- **Données partagées** (`usePage().props`) : concern `InertiaShared` (inclus par
  `InertiaController`), typées dans `app/frontend/types/inertia.d.ts`. Garder les
  deux alignés. Un contrôleur qui ne peut pas hériter d'`InertiaController` (ex.
  `Guide::ChaptersController`, qui garde ses droits du Guide) inclut `InertiaShared`.
- **Liens** : `<Link>` d'Inertia entre écrans React (visite JSON, sans
  rechargement) ; un simple `<a href>` vers un écran Slim (chargement complet).
- **Formulaires** : `useForm` ou `<Form>` d'Inertia. Le contrôleur répond par
  `redirect_to` en cas de succès, et par `redirect_back inertia: { errors: … }`
  (ou `render inertia:` avec `errors`) en cas d'échec. Le jeton CSRF passe tout
  seul (cookie `XSRF-TOKEN`, lu par le client Inertia).

## Cohabitation avec Turbo

Les écrans Slim gardent Turbo Drive et Stimulus. Pour qu'aucun des deux ne
remplace l'autre par morceaux, la mise en page (`layouts/application.html.slim`)
ajoute sur un écran React :

- le script `inertia.tsx` avec `data-turbo-track="reload"` et
  `<meta name="turbo-visit-control" content="reload">` : arriver sur un écran
  React depuis Turbo, ou en partir, fait un chargement complet ;
- `<body data-turbo="false">` : les liens de la page (barre latérale comprise)
  ne passent pas par Turbo Drive ;
- `utils/inertia_turbo.ts` : le bouton « Précédent » qui revient sur une page
  Turbo recharge cette page au lieu de laisser Inertia la chercher en JSON.

`application.js` (Stimulus, CSS, palette ⌘K) reste chargé sur les écrans React :
la coquille v2 en a besoin.

## Développement, CI, déploiement

- Dev : `bin/dev` (Vite) + `rails s`, comme avant. Le Fast Refresh garde l'état
  de la page quand on modifie un `.tsx`.
- `yarn typecheck` (TypeScript) et `yarn test` (Vitest) tournent en CI avant RSpec.
- Hatchbox : rien à changer. `assets:precompile` → `vite build` construit aussi
  `inertia.tsx` (dépendances de dev comprises, comme pour Vite).
- Après un déploiement, la version des assets change (`config.version`) : un
  navigateur resté ouvert sur un écran React recharge la page au clic suivant.

## Limites connues

- Vite est encore en 3.2 (épinglé avec `vite_ruby` 3.2, voir Gemfile) : pas de
  plugin `@inertiajs/vite` (Vite 7+), d'où la résolution des pages à la main
  dans `inertia.tsx`. Vitest embarque son propre Vite récent, sans effet sur le build.
- Pas de rendu serveur (SSR) : les écrans internes n'en ont pas besoin.
