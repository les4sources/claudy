# Écrans React de la nouvelle interface

Décision de Michael (2026-12-15) : **les nouveaux écrans de la nouvelle interface
s'écrivent en React**. Élargie le 2026-12-21 : **toute la nouvelle interface passe
en React**, lot par lot (plan : 11 lots, le socle commun d'abord). Tant qu'un
écran n'est pas porté, il reste en Slim + Turbo + Stimulus : les deux mondes
cohabitent. Un écran porté garde son adresse, son contrôleur et ses services ;
sa vue Slim est supprimée quand l'écran React est en production.

Hors périmètre : le tunnel public (réservation, bons cadeaux, page séjour du
client), le portail des artisans, les pages Devise et les emails.

Une exception (Michael, 2026-12-22) : le formulaire public des mises au vert,
`/reservation/mise-au-vert`, écrit en React dès le départ. Il ne vit pas dans la
coquille v2 : contrôleur `Public::RetreatsController`, layout `retreat`, point
d'entrée `entrypoints/retreat.tsx` et charte du funnel (`retreat.css`, préfixe
`mav-`). Les pages de `pages/public/` ne sont pas dans le bundle d'`inertia.tsx`.
Le formulaire des stages, `/reservation/stage` (Michael, 2026-12-26), suit le même
chemin et partage ses blocs (`components/retreats`), au tutoiement.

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
- **La fenêtre allumée** (Michael, 2026-12-21) : la fenêtre du logo est le signe de l'interface. Le jaune plein y veut dire « ça attend une réponse » : `PageHeader waiting={['le repas']}` (une vitre par chose, `[]` = rien n'attend, absent = l'écran n'en sait rien), `Card waiting={3}` (la carte s'allume ; `badge` = un simple compte). Quand `waiting` tombe à zéro en place (`preserveState`), la lumière baisse et le bloc dit « Plus rien n’attend » tout seul (`useWentOut`) : rien à coder. Pas de `.ui-hl` dans la phrase d'un écran React. Les vues Slim gardent l'ancien en-tête jusqu'à leur portage.
- **Huit rôles de texte** (2026-12-21) : `--ui-t-display`, `-large`, `-phrase`, `-head`, `-read`, `-body`, `-small`, `-label`. Jamais de `text-[13px]` ni de `font-size` en px dans un écran ; `.ui-body` et `.ui-small` suffisent presque toujours.
- **Les quatre familles** (2026-12-21) : séjour, table, activité, argent. `Row` et `Stat` teintent leur pictogramme tout seuls (`components/ui/family.ts`) ; `Badge tone="table"` pour une étiquette. Jamais pour un état (`Status`).
- **Design system v2** : réutiliser `app/frontend/components/ui` (PageHeader,
  Card, Rows/Row, Status, Icon), qui posent les mêmes classes `.ui-*` que les vues
  Slim. Un nouveau composant commun va là, pas dans une page. Pictogrammes et
  formes de statut sont des copies exactes d'`InterfaceHelper::ICONS` /
  `STATUS_SHAPES` : copier la ligne Ruby dans `components/ui/glyphs.ts`
  (`spec/frontend/design_system_parity_spec.rb` vérifie l'égalité).
- **Tutoiement** et textes en français, comme partout dans Claudy.
- **Listes déroulantes cherchables** : la règle de Claudy vaut aussi en React,
  jamais de `<select>` nu : `SearchableSelect` (`spec/lib/searchable_selects_spec.rb`
  refuse un `<select>` dans `app/frontend/pages` et `components`).
- **Données partagées** (`usePage().props`) : concern `InertiaShared` (inclus par
  `InertiaController`), typées dans `app/frontend/types/inertia.d.ts`. Garder les
  deux alignés. Un contrôleur qui ne peut pas hériter d'`InertiaController` (ex.
  `StaysController`, dont une partie des écrans est encore en Slim) inclut `InertiaShared`.
- **Liens** : `<Link>` d'Inertia entre écrans React d'une MÊME section (visite
  JSON, sans rechargement) ; un simple `<a href>` vers un écran Slim ou vers une
  autre section (chargement complet). La coquille v2 (barre latérale, onglets
  de section) est rendue par Rails une fois, au chargement : une visite Inertia
  ne la met pas à jour.
- **Formulaires** : `useForm` ou `<Form>` d'Inertia. Le contrôleur répond par
  `redirect_to … notice:` en cas de succès, et par `redirect_to …, inertia: { errors: … }`
  (ou `render inertia:` avec `errors`) en cas d'échec. Les clés d'erreur passent
  en camelCase comme les props (`essai.amount_cents` → `essai.amountCents`). Le
  jeton CSRF passe tout seul (cookie `XSRF-TOKEN`, lu par le client Inertia).
- **Messages flash** : `notice`, `info`, `alert` arrivent dans `page.flash`
  (`config.flash_keys`) et s'affichent par `Flash`, posé sur toutes les pages
  par `PageFrame` (`layout` de `createInertiaApp`). La mise en page ne rend pas
  `layouts/components/messages` sur un écran React (sinon en double).
- **Connexion coupée** : `Flash` le dit tout seul pour toute visite Inertia
  (« Réessayer » pour une page ; jamais pour un envoi, qui a pu arriver). Ne pas
  vider un champ ni fermer une fenêtre dans `onFinish`, qui vient aussi après un
  échec : `onSuccess`, ou `sendVisit` (`utils/visits`) quand un bloc attend la
  réponse. Un écran qui affiche déjà l'échec rend `false` depuis `onNetworkError`.

## Le socle commun (`app/frontend/components/ui`)

Catalogue complet : **`/design-system`** (`DesignSystemController`, page
`pages/design_system/show.tsx`, démos dans `components/design_system/`). Une
page par bloc : quand s'en servir, ce qu'il remplace, ses variantes, ses états
(vide, erreur, chargement, désactivé), et la ligne de code qui le produit. Les
démos de filtres, de tri et de pagination passent par l'adresse et Rails comme
un vrai écran ; formulaire et gestes postent vers `/design-system/essai` et
`/design-system/geste` (rien n'est enregistré). Tout nouveau
bloc, toute nouvelle variante y entre (`catalog.ts`). Michael a relancé le
portage des écrans existants le 2026-12-26 (« Il faut qu'on passe toute la
nouvelle interface en React »), lot par lot ; lot 1 fait : Aujourd'hui, Mes notes
de frais, Activité récente ; lot 2 fait :
Agenda, Notifications, fiche séjour ; lot 3 : Cuisine, Activités, Coworking, Bons cadeaux, Clients et fusion de séjours ; lot 4 : Projets et actions, Cycles, Rassemblements et leurs types, registre des décisions, agenda des Sourciers ; lots 5 à 7 et 9 : Guide et Documents,
Facturation, Situation, Comptes et Reporting, Comptabilité, Paramètres ; séjours :
liste, pré-confirmation, feuille de bar et formulaire.

| Besoin | Composant | Remplace |
| --- | --- | --- |
| Choisir dans une liste | `SearchableSelect` (`options` = `select_options(records)` côté Rails) | `<select>` + contrôleur `searchable-select` |
| Champ texte, date, note | `TextField`, `DateField`, `TextArea` | `f.text_field`, `f.date_field`, `f.text_area` |
| Montant en euros | `MoneyField` (dit quand il ne lit pas le montant) + `toCents()` / `centsToInput()` ; `null` = illisible, jamais `?? 0` (`utils/money`) | champs `*_euros` |
| Case à cocher, fichier | `CheckboxField`, `FileField` (un `File` dans `useForm` part en multipart) | `f.check_box`, `file_field_tag` |
| Pied de formulaire | `FormActions`, classes `.ui-form`, `.ui-form-row` | — |
| Panneau latéral, fenêtre | `Dialog kind="drawer"` / `kind="modal"` (une saisie en cours est protégée ; `dirty` pour le dire soi-même), `FullScreen` | cadre Turbo `modal`, `render layout: "modal"` |
| « Tu es sûr·e ? » | `Confirm` (« Annuler le séjour » : `cancelLabel="Garder le séjour"`) | `turbo_confirm` (le `confirm()` du navigateur) |
| Tableau | `Table` (carte compacte par ligne sous `md`, rangée par `mobile` sur chaque colonne ; `totals`, `detail`, `group` pour un intertitre par mois, `rowProps`) | tableaux + contrôleur `stacked-table` |
| Pastilles de choix (période, vue, structure) | `Segmented` (liens, l'adresse garde le choix) | `.ui-seg` en Slim, `finance/shared/entity_filter` |
| Message flash | `Flash` (automatique, collé en haut de l'écran ; un refus reste jusqu'à la croix) | `layouts/components/messages` |
| Geste sur la page | `router.patch(url, data, keep)` (`utils/visits`) puis `redirect_to` côté Rails | réponse Turbo Stream |
| Carte, lignes, statut, avatar, menu ⋯, personnes, texte riche | `Card`, `Rows`/`Row`, `Status`, `Avatar`, `Menu`, `PeoplePicker`, `RichTextEditor` | `ui_*` de `InterfaceHelper` |
| En-tête d'écran | `PageHeader` (`crumbs`, `over`, `tags`, `procedure`, `phrase`, `intro`, `waiting`, `actions`) | `layouts/components/page_header` |
| Formulaire long | `FormSection`, `FormErrors` (l'écran revient au résumé, chaque erreur mène à son champ), `UnsavedGuard` (quitter sans enregistrer, Retour compris) | `finance/shared/form_errors` |
| Bouton, geste | `Button` (`primary` / `secondary` / `ghost` / `danger`), `loading` pendant un envoi, `IconButton`, `ActionButton` (poste, `confirm` en option, `iconOnly`), `CopyButton` | `button_to`, `turbo_confirm`, clipboard |
| Geste réversible | `Toast` avec « Annuler » | contrôleur `undo-toast` |
| État, catégorie | `Status` (forme + mot, 6 états) ; `Badge` (étiquette, un ton) | les 42 helpers `*_badge` |
| Numéro de compte, code, référence | `Code` | `span.font-mono` |
| Montant | `Money` (`signed`, `strong`), `formatCents` (`utils/money`) | `number_to_currency` |
| Fiche libellé → valeur | `Facts` | `dl/dt/dd` |
| Chiffres clés | `Stats` + `Stat` (`trend`) | `site_stats/kpi`, `ui-acc-stat` |
| Onglets de page | `Tabs` (liens) ; une vue d'une même liste reste `Segmented` | `kitchen/settings_tabs` |
| Vide, chargement, encart | `Empty` (courte ou `title` + `action`), `Skeleton`, `Notice` (`info` / `ok` / `todo` / `no`) | « Aucun… » à la main |
| Filtres d'une liste | `FilterBar`, `SearchFilter`, `ChipFilter`, `ActiveFilters`, `visitWithParam` (tout dans l'adresse) | `auto-submit`, `shared/_search_field` |
| Un mois, ce qui dure et ce qui attend | `MonthCalendar` (`month`, `day`, `today`, `events`, `hrefFor(mois, jour)` ; Rails envoie tout ce qui touche les semaines affichées ; `overnight` pour une nuitée) | — |
| Tableau triable, pages | `Table` `sort={{ key, direction, hrefFor }}`, `Pagination` | tri et pagy à la main |
| Repli, avancement, galerie, infobulle | `Disclosure`, `ProgressBar` / `Steps`, `Gallery`, `Tooltip` / `Term` | — |
| Lignes devant une heure ou une personne, ligne entière cliquable | `Row` : `time`, `lead`, `whole` | `.ui-row` écrit à la main |
| Fil de commentaires d'une fiche | `CommentThread` (`components/comments`) + `Comments::ThreadProps` côté Rails | `Comments::ThreadComponent` |
| Ouvrir la fiche d'un séjour | `StayModal` autour de l'écran + `link={OPEN_STAY}` sur le lien | `pages/calendar/_stay_modal` |
| Fil de discussion | `Thread` (`onSend` reçoit le message en HTML et rend `sendVisit(…)` ; en cas d'échec, le message reste) | `Comments::ThreadComponent` |

Un besoin qui revient sur deux écrans devient un composant ici, jamais une copie.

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

## Piège : plusieurs lignes et un fichier

Dès qu'un `File` est dans l'envoi, Inertia passe en multipart et écrit un tableau
d'objets `lignes[][id]`. Rails recolle alors l'`id` d'une ligne à sa voisine
neuve. Envoyer les `*_attributes` en objet numéroté (`{ 0: …, 1: … }`), comme
`components/expense_reports/ReportForm.tsx`.

## Piège : finir un envoi sur un écran Slim

`redirect_to` vers une page Slim après un `form.post` arrive en HTML dans la fenêtre
d'erreur d'Inertia. Utiliser `redirect_out url, notice: …` (`InertiaController`).

## Piège : une valeur calculée à la demande

Une valeur lourde se donne en bloc (`weeks: -> { … }`) : Inertia ne la calcule que
si la page la demande (`<Link except={['weeks']}>`). Inertia évalue ce bloc DANS le
contrôleur (`instance_exec`) : depuis un présentateur, les méthodes appelées sans
objet n'existent plus. Donner une méthode à la place, `weeks: method(:weeks).to_proc`
(exemple : `Agenda::PageProps#lazy`).

## La fiche séjour, en page et en panneau

Une seule fiche (`components/stays/StaySheet`) sert `/stays/:id` et le panneau
latéral, ouvert depuis n'importe quel écran, React ou Slim, par le contrôleur
Stimulus `stay-details` (`components/stays/mount.tsx`, chargé à la demande).

- `Stays::SheetProps` calcule toute la fiche ; `GET /stays/:id.json` la donne au panneau.
- Un geste est un `fetch` JSON (`components/stays/sheet.ts`). Le contrôleur inclut
  `StaySheetResponse` et répond `respond_with_sheet(stay, notice:, alert:)` : la fiche
  entière à jour, 422 en cas de refus. Pas de Turbo Stream, pas de rechargement.
- En spec : `spec/support/stay_sheet_helpers.rb` (`sheet_of(stay)`, `sheet_notice`…).
