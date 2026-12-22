---
name: Claudy
description: La nouvelle interface de l'app des 4 Sources, papier crème, encre verte et coup de feutre jaune.
colors:
  teal: "#224246"
  teal-soft: "#2e585d"
  teal-deep: "#182f32"
  paper: "#faf6f0"
  paper-2: "#fbf9f5"
  surface: "#f3f6f5"
  white: "#ffffff"
  ink: "#224246"
  ink2: "#4b6265"
  ink3: "#5c6f72"
  line: "#e7dfd2"
  line-soft: "#efe9df"
  control: "#7a8d8f"
  side-muted: "#c1cacb"
  yellow: "#eac20b"
  yellow-tint: "#fcf4cc"
  warn-ink: "#6f5b00"
  red-tint: "#fbe6e2"
  red-ink: "#b83a2a"
  green: "#00a96d"
  green-tint: "#dcf3ea"
  green-ink: "#00744b"
  blue-tint: "#e4ecff"
  blue-ink: "#3a63b8"
  orange-tint: "#ffe6db"
  orange-ink: "#a2431f"
  blue-mid: "#9db3e6"
  stay-tint: "#d6e4e2"
  activity-tint: "#edf2cd"
  activity-ink: "#5a6716"
  table-tint: "#ffdcb5"
  table-ink: "#8a4508"
  money-tint: "#ece3d6"
  money-ink: "#6b5437"
typography:
  display:
    fontFamily: "Averia Serif Libre, Georgia, serif"
    fontSize: "36px"
    fontWeight: 700
    lineHeight: 1.1
    letterSpacing: "-0.01em"
  phrase:
    fontFamily: "Averia Serif Libre, Georgia, serif"
    fontSize: "24px"
    fontWeight: 400
    lineHeight: 1.45
  figure:
    fontFamily: "Averia Serif Libre, Georgia, serif"
    fontSize: "30px"
    fontWeight: 700
    lineHeight: 1
  headline:
    fontFamily: "Averia Serif Libre, Georgia, serif"
    fontSize: "21px"
    fontWeight: 700
    lineHeight: 1.2
  title:
    fontFamily: "Be Vietnam Pro, system-ui, -apple-system, Segoe UI, sans-serif"
    fontSize: "15px"
    fontWeight: 700
  body:
    fontFamily: "Be Vietnam Pro, system-ui, -apple-system, Segoe UI, sans-serif"
    fontSize: "15px"
    fontWeight: 500
  action:
    fontFamily: "Be Vietnam Pro, system-ui, -apple-system, Segoe UI, sans-serif"
    fontSize: "15px"
    fontWeight: 600
    lineHeight: 1
  small:
    fontFamily: "Be Vietnam Pro, system-ui, -apple-system, Segoe UI, sans-serif"
    fontSize: "13px"
  label:
    fontFamily: "Be Vietnam Pro, system-ui, -apple-system, Segoe UI, sans-serif"
    fontSize: "12px"
    fontWeight: 700
    letterSpacing: "0.1em"
rounded:
  badge: "7px"
  nav: "10px"
  input: "12px"
  notice: "14px"
  card: "18px"
  dialog: "20px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
  page-header: "28px"
components:
  button-primary:
    backgroundColor: "{colors.teal}"
    textColor: "{colors.white}"
    typography: "{typography.action}"
    rounded: "{rounded.pill}"
    padding: "0 18px"
    height: "44px"
  button-primary-hover:
    backgroundColor: "{colors.teal-soft}"
  button-secondary:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    typography: "{typography.action}"
    rounded: "{rounded.pill}"
    padding: "0 18px"
    height: "44px"
  button-secondary-hover:
    backgroundColor: "{colors.surface}"
  button-danger:
    backgroundColor: "{colors.red-ink}"
    textColor: "{colors.white}"
    typography: "{typography.action}"
    rounded: "{rounded.pill}"
    padding: "0 18px"
    height: "44px"
  input:
    backgroundColor: "{colors.white}"
    textColor: "{colors.ink}"
    typography: "{typography.body}"
    rounded: "{rounded.input}"
    padding: "8px 12px"
    height: "44px"
  card:
    backgroundColor: "{colors.white}"
    rounded: "{rounded.card}"
  status-ok:
    backgroundColor: "{colors.green-tint}"
    textColor: "{colors.green-ink}"
    rounded: "{rounded.pill}"
    padding: "0 10px 0 8px"
    height: "26px"
  status-todo:
    backgroundColor: "{colors.yellow-tint}"
    textColor: "{colors.warn-ink}"
    rounded: "{rounded.pill}"
    padding: "0 10px 0 8px"
    height: "26px"
  badge:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink2}"
    rounded: "{rounded.badge}"
    padding: "0 9px"
    height: "24px"
  toast:
    backgroundColor: "{colors.teal-deep}"
    textColor: "{colors.white}"
    rounded: "{rounded.pill}"
    padding: "6px 6px 6px 18px"
---

# Design System: Claudy

<!-- Relevé dans le code le 2026-12-21, branche claude/design-system-14-correctifs. Le design system est encore en cours de documentation sur /design-system : en cas d'écart, le catalogue et ui_v2.css l'emportent, et ce fichier se met à jour. -->

## Overview

**Creative North Star: "Le carnet du domaine"**

Un carnet partagé, soigné et lisible, que chacun ouvre pour sa journée. Le fond est un papier crème, l'encre est un vert profond, et un coup de feutre jaune marque ce qui compte. Une voix en serif douce s'adresse à la personne ; une linéale nette fait le travail. L'ensemble est calme : la couleur vive est rare, donc elle se voit.

Ce fichier décrit la **nouvelle interface** seulement (`body.ui-v2`). L'ancienne interface, le tunnel public et les portails ont leur propre style et ne servent pas de modèle ici. La référence vivante est le catalogue `/design-system` : 34 entrées, avec leurs variantes et leurs états. Les valeurs vivent dans `app/frontend/stylesheets/ui_v2.css`, les composants dans `app/frontend/components/ui`.

**Key Characteristics:**

- Papier crème, cartes blanches, encre verte ; la barre latérale est la seule grande surface sombre.
- Le jaune signale ce qui attend ou ce qui compte, jamais un texte.
- Deux polices, deux rôles : Averia parle, Be Vietnam Pro travaille.
- Un état se lit sans la couleur : une forme et un mot.
- Des actions en pastille, des champs et des cartes aux coins doux.
- Du plat dans la page ; l'ombre pour ce qui flotte au-dessus.

## Colors

Une encre verte sur du papier chaud, un seul accent vif, et des teintes de signal pâles.

### Primary

- **Encre du domaine** (`teal`) : le texte, l'action principale, le choix actif, la barre latérale. Sa version plus claire (`teal-soft`) répond au survol de l'action principale ; la plus sombre (`teal-deep`) porte les infobulles et le message en bas d'écran.

### Secondary

- **Jaune feutre** (`yellow`) : la vitre et la carte allumées (écrans React), le surlignage d'un mot de la phrase d'en-tête (vues Slim seulement), les compteurs, l'onglet actif, le soulignement au survol, le contour de focus sur fond sombre.

### Tertiary

Les signaux vont par paire, une teinte de fond et son encre :

- **À faire** (`yellow-tint` / `warn-ink`)
- **Fait, confirmé** (`green-tint` / `green-ink`) ; le vert plein (`green`) ne sert qu'à une étape franchie.
- **En cours, information** (`blue-tint` / `blue-ink`)
- **Refusé, erreur, suppression** (`red-tint` / `red-ink`)

Quatre familles disent de quoi on parle (écrans React), dans des teintes tirées de la marque :

- **Séjour** (`stay-tint` / `teal`) : lits, tentes, salles, arrivées et départs.
- **Table** (`table-tint` / `table-ink`) : repas, buffets, cuisine.
- **Activité** (`activity-tint` / `activity-ink`) : balades, ateliers.
- **Argent** (`money-tint` / `money-ink`) : factures, notes de frais, bons cadeaux.

Le reste (agenda, personnes, messages) reste neutre.

### Neutral

- **Papier** (`paper`) : le fond de toutes les pages. **Papier calme** (`paper-2`) : pieds de fenêtre, survol d'une ligne de tableau.
- **Blanc** (`white`) : les cartes, les champs, les fenêtres.
- **Brume** (`surface`) : survol, pastilles neutres, champ désactivé.
- **Encres** : `ink` pour le texte, `ink2` pour le secondaire, `ink3` pour le discret. `ink3` est la plus pâle permise pour du texte.
- **Lignes** : `line` borde les cartes, `line-soft` sépare les lignes, `control` borde les champs et les boutons.

### Named Rules

**The Rare Yellow Rule.** Le jaune dit « regarde ici ». Il ne sert jamais de couleur de texte, ni de décor.

**The Shape and Word Rule.** Un état est une forme et un mot ; la couleur ne fait que confirmer. Test : l'écran reste compréhensible imprimé en noir.

**The Family Is Not a State Rule.** Une famille teinte un pictogramme ou une étiquette, jamais un fond de carte ni un statut. Le pictogramme ou le mot dit la même chose sans la couleur.

**The Single Teal Action Rule.** Une seule action principale teal par écran.

## Typography

**Display Font:** Averia Serif Libre (repli Georgia, serif)
**Body Font:** Be Vietnam Pro (repli system-ui, sans-serif)
**Label/Mono Font:** la mono du système (`ui-monospace`), pour les codes seulement

Huit rôles, et pas d’autre taille dans un écran React (`--ui-t-*` dans `ui_v2.css`, en rem pour suivre la taille de texte du navigateur). Les écrans Slim pas encore portés gardent leurs tailles.

Averia a des contours un peu usés, comme imprimés : elle donne la voix. Be Vietnam Pro est nette et tient en petit. Les deux sont hébergées avec l'app.

### Hierarchy

- **Display** (`display`, `.ui-h1`) : le titre de l'écran. 28px sur téléphone.
- **Phrase** (`phrase`, `.ui-phrase`) : une phrase sous le titre qui dit l'essentiel, 44 caractères de large au plus. 21px sur téléphone. Aussi les titres de fenêtre et d'état vide.
- **Figure** (`figure`, `--ui-t-large`, `.ui-stat-v`) : les chiffres clés. 26px sur téléphone.
- **Headline** (`headline`, `.ui-h2`) : le titre d'une carte ou d'une partie. 20px sur téléphone.
- **Read** (`--ui-t-read`, 16px) : ce qui se lit en paragraphes, 62 caractères de large au plus.
- **Title** (`title`, `.ui-h3`) : le titre d'une carte, en Be Vietnam Pro.
- **Body** (`body`) : tout ce qui se travaille : texte, champs, tableaux, boutons. Les champs passent à 16px sur téléphone, sinon l'iPhone zoome.
- **Small** (`small`) : aides, erreurs, sous-lignes, dates.
- **Label** (`label`, `.ui-over`) : surtitres et en-têtes de colonne, en petites capitales espacées.

### Named Rules

**The Two Voices Rule.** Averia parle à la personne (titres, phrases, chiffres clés) ; Be Vietnam Pro fait le reste. Jamais Averia dans un bouton, un champ ou un tableau.

**The Tabular Figures Rule.** Montants, compteurs et colonnes de nombres sont en chiffres tabulaires, les montants alignés à droite.

## Layout

- **Coquille** : barre latérale de 76px, toujours en icônes avec infobulles ; contenu centré, 1280px au plus, marges de 32px en haut et 44px sur les côtés.
- **1280px et moins** : marges latérales de 32px. **De 761 à 1100px** : la barre devient un rail de 92px, les écrans en deux colonnes passent en une.
- **760px et moins** : la barre disparaît, remplacée par une barre du haut et cinq onglets en bas (76px) ; marges de 16px ; les zones sûres du téléphone sont respectées.
- **Rythme** : surtout 4, 8, 12, 16 et 20px à l'intérieur d'un bloc, 28px sous l'en-tête de page. Le code contient encore beaucoup de valeurs intermédiaires (6, 7, 10, 14px) : reprendre les pas du frontmatter pour ce qui est neuf.
- **Tableaux** : sous 768px, chaque ligne devient une fiche compacte, l'essentiel en tête ; au-dessus, un tableau trop large défile et sa première colonne reste visible.
- **Fenêtres** : sur téléphone, la fenêtre centrée monte du bas et le panneau prend tout l'écran.

## Elevation & Depth

La page est plate. Les cartes se détachent par le blanc sur le papier et un bord sable de 1.5px, sans ombre. Une ombre dit qu'un élément est posé au-dessus de la page. Toutes sont teintées de vert, étroites et décalées vers le bas.

### Shadow Vocabulary

- **Liste et menu** (`0 14px 32px -14px rgba(24, 47, 50, .35)`) : liste cherchable, menu ⋯.
- **Message** (`0 14px 36px -12px rgba(24, 47, 50, .6)`) : le message en bas d'écran.
- **Fenêtre** (`0 24px 60px -24px rgba(24, 47, 50, .5)`) : la fenêtre centrée.
- **Panneau** (`-18px 0 40px -18px rgba(24, 47, 50, .45)`) : le panneau qui entre par la droite.
- **Post-it** (`0 1px 1px rgba(24, 47, 50, .08), 0 6px 12px -8px rgba(24, 47, 50, .45)`) : l'exception, une note posée sur la page.

Derrière une fenêtre, le voile est vert sombre (`rgba(24, 47, 50, .38)`).

Le mouvement est court et utile : 0.12 à 0.25s pour un changement d'état, 0.22s pour l'entrée d'un panneau. Les animations d'entrée ne jouent que si la personne n'a pas demandé moins de mouvement.

**The Last Light Rule.** Une seule exception, 0.9s : quand la dernière chose qui attendait est réglée sous les yeux de la personne, la lumière de la fenêtre baisse et l'écran dit « Plus rien n'attend ». Jamais à l'ouverture d'un écran, jamais pour une chose réglée parmi d'autres, et rien ne se bloque pendant ce temps. Pas de confettis ni de félicitations ailleurs.

## Shapes

Des coins doux, dont le rayon suit la nature de l'objet : la pastille complète (`pill`) pour ce qui s'actionne ou dit un état, `input` pour ce qui se remplit, `card` pour ce qui contient (16px sur téléphone), `dialog` pour ce qui s'ouvre. Les étiquettes ont un coin plus serré (`badge`) pour ne pas se confondre avec un statut ou un bouton. Les avatars sont toujours ronds.

Le trait courant fait 1.5px. Un bord en tirets signifie « pas encore » (statut en attente, personne à désigner). Les pictogrammes sont des tracés de 1.75px sur une grille de 24px, et accompagnent un mot ; seuls, ils ont un nom lu par les lecteurs d'écran et une infobulle.

## Components

### Buttons

Francs et ronds, 44px de haut, 36px en petit dans les lignes et les cartes.

- **Primary** : teal plein, survol `teal-soft`. Placé en premier, à gauche.
- **Secondary** : blanc, bord `control`, survol `surface`. Le choix par défaut.
- **Ghost** : sans bord ni fond, voile vert à 7 % au survol. Pour « Annuler ».
- **Danger** : rouge plein, survol `#9c2f21`. Pour ce qui supprime.
- **États** : focus en contour teal de 2px décalé de 2px (jaune sur fond sombre) ; désactivé à 55 % d'opacité ; envoi en cours avec un rond qui tourne, largeur et focus conservés.

### Chips

Pastilles blanches bordées de sable, 40px de haut ; choisies, elles passent en teal plein. `Segmented` réunit des choix exclusifs dans une même pastille ; `ChipFilter` permet d'en cocher plusieurs.

### Status and Badges

- **Status** : six états, pas un de plus. `wait` (en attente, tirets), `pre` (en cours), `todo` (à faire), `ok` (fait), `no` (refusé), `off` (éteint). Chacun a sa forme.
- **Badge** : une catégorie ou une origine. Coin serré, pas de forme.

### La fenêtre allumée

Le signe de la nouvelle interface (écrans React) : la fenêtre à quatre vitres du logo. Le soir, une fenêtre allumée dit que quelqu'un attend. Dans l'en-tête, une vitre jaune par chose qui attend une réponse, quatre au plus, toujours nommées en toutes lettres sous la phrase. Dans un état vide plein, elle est éteinte sur fond teal.

**The Lit Window Rule.** Une vitre ou une carte s'allume seulement si quelque chose attend une réponse, jamais pour décorer ni mettre en valeur.

### Cards / Containers

- **Style** : blanc, bord `line` de 1.5px, sans ombre, en-tête à 16px 20px 10px, corps à 2px 20px 16px.
- **Arche** (écrans React) : l'en-tête de la carte est l'arche de la fenêtre, titre centré en Averia, bord teal. Avec `waiting`, elle passe au jaune et dit « 3 attendent » ; `badge` n'est qu'un compte.
- **Contenu** : une carte répond à une question. Un lien de pied mène à la liste complète.

### Inputs / Fields

- **Style** : blanc, bord `control`, 44px de haut, libellé au-dessus (13.5px, 600).
- **Focus** : contour teal de 2px. **Erreur** : bord et message `red-ink` sous le champ. **Désactivé** : fond `surface`.
- **Choix** : toujours la liste cherchable (`SearchableSelect`), même pour trois options.
- **Montant** : aligné à droite, « € » dans le champ.

### Tables

En-têtes en petites capitales, lignes séparées par `line-soft`, survol `paper-2`, totaux en gras. La première colonne nomme la ligne.

### Calendrier du mois

- **Rubans** : du lundi au dimanche, chaque jour en deux moitiés ; une nuitée va du milieu de l'arrivée au milieu du départ, deux séjours qui se croisent tiennent sur la même rangée. La teinte et le pictogramme disent la famille, la forme dit l'état : plein (confirmé), rayé (pré-confirmé), pointillé (en attente), jaune plein (ça attend).
- **Trois rangées au plus**, puis « + 2 autres », qui s'allume en jaune si ce qu'il cache attend une réponse.
- **Aujourd'hui** : le numéro dans un rond teal. **Jour choisi** : cadre teal, sa liste sous la grille.
- **À l'étroit** (bloc de moins de 560px) : les rubans deviennent des traits, la liste du jour dit les noms.

### Navigation

- **Barre latérale** : fond teal, entrées de 40px avec pictogramme et mot ; l'entrée active est une pastille blanche, un compteur jaune dit ce qui attend.
- **Onglets** : soulignement jaune de 3px sur l'onglet actif. Ils séparent les parties d'un écran ; les vues d'une même liste passent par `Segmented`.

### Feedback

- **Toast** : pastille `teal-deep` en bas d'écran, bouton « Annuler » jaune.
- **Notice** : encart teinté dans la page, forme et mot, coins de 14px.
- **Dialog** : fenêtre de 560px (860px en large) ou panneau de 640px, titre en Averia, pied sur `paper-2`.

### Coup de feutre (signature)

`.ui-hl` surligne un mot de la phrase d'en-tête d'un trait de feutre irrégulier. Un par écran, sur le fait qui compte. Vues Slim seulement : sur un écran React, la fenêtre allumée le remplace.

### Post-it (signature)

De petites notes de couleur, à peine penchées (moins d'un degré), pour ce que quelqu'un a laissé aux autres. Elles se redressent au survol. Réservées aux notes humaines, jamais à un message de l'app.

## Do's and Don'ts

### Do:

- **Do** partir du catalogue `/design-system` et de `app/frontend/components/ui` ; un nouveau bloc commun y entre avec sa page.
- **Do** lire les couleurs dans les jetons `--ui-*`, jamais en dur.
- **Do** tenir le contraste AA : 4.5:1 pour le texte, 3:1 pour les bords des contrôles.
- **Do** garder 44px pour ce qui se touche. Une forme plus petite (petit bouton, pastille) garde sa taille à l'œil et étend sa zone de toucher.
- **Do** nommer le bouton par son geste : « Confirmer le séjour », pas « OK ».
- **Do** dire l'essentiel en une phrase sous le titre, et tutoyer.
- **Do** écrire les titres avec une majuscule au premier mot seulement : « Notes de frais ».
- **Do** laisser filtres, onglets, tri et pages dans l'adresse, pour partager et revenir en arrière.

### Don't:

- **Don't** mettre deux boutons teal côte à côte.
- **Don't** écrire en jaune, ni en gris plus pâle que `ink3`.
- **Don't** reprendre l'indigo ou le bleu Tailwind de l'ancienne interface.
- **Don't** mettre une ombre sur une carte, ni une carte dans une carte.
- **Don't** dire un état par la seule couleur.
- **Don't** utiliser une liste déroulante du navigateur ni son `confirm()`.
- **Don't** ouvrir une fenêtre depuis une fenêtre.
- **Don't** mettre le texte d'exemple à la place du libellé.
- **Don't** ajouter une taille de texte ou un rayon hors du frontmatter : le code en compte déjà trop.
