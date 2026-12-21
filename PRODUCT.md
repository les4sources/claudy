# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Claudy est d'abord l'outil interne des 4 Sources, un tiers-lieu porté par un collectif de familles au Domaine d'Ahinvaux (Yvoir, Belgique). Il n'y a pas un utilisateur principal unique : **chaque section a le sien, et c'est lui qui l'emporte quand les besoins se contredisent.**

| Section | Utilisateur principal | Ce qu'il vient faire |
| --- | --- | --- |
| Accueil : séjours, clients, activités, cuisine, coworking, bons cadeaux, ligne de garde | Le Pôle Accueil | Répondre à une demande, composer et confirmer un séjour, voir qui arrive et ce qui attend une réponse. |
| Comptabilité, Documents | Le rôle Administratif | Encoder, rapprocher, clôturer : du travail en série, sur de longues listes. |
| Situation financière | Les Sourciers | Comprendre où en est chaque structure et décider. |
| Agenda, Cycles, Rassemblements, Projets, Guide et le reste | Les Sourciers (membres du collectif) | Voir la journée, planifier et suivre leurs actions, préparer une réunion, retrouver une procédure. |

Rôles plus étroits, cumulables : Communication (événements et activités), Kid (calendrier et carte, en lecture), Ânier·ère et Porteur·euse (le Guide, en lecture). Un porteur d'activité externe peut avoir un compte restreint à ses propres activités.

**Audience secondaire, sans compte interne :** les clients (réservation, page du séjour, paiement, bons cadeaux, espace client) et les artisans en dépôt-vente (portail). Ils arrivent souvent par un lien reçu par email. Ces pages ont leurs propres contraintes, notées plus bas.

## Product Purpose

Claudy est la mémoire opérationnelle et l'outil de gestion quotidien du domaine : l'hospitalité (gîtes, salles, repas, activités), l'argent, et la vie du collectif.

Il réussit quand :

- **Une seule source de vérité** : ce qui vivait dans des tableurs, des formulaires externes ou sur papier se gère dans Claudy.
- **Tout le collectif s'en sert** : chacun fait ses gestes seul, sans formation ni aide.
- **Moins de temps administratif** : moins d'allers-retours avec les clients, moins d'encodage.
- **Des finances lisibles** : le collectif comprend ses comptes et décide sur des chiffres justes.

## Positioning

Un seul fil, taillé sur les usages du lieu : un séjour relie hébergement, espaces, repas et activités jusqu'au paiement et au grand livre, dans la même app que les cycles, les pôles, les réunions et la carte du domaine. Un logiciel hôtelier s'arrête à la réservation ; un logiciel du commerce impose sa façon de faire. Claudy épouse celle du collectif.

Ce n'est pas un SaaS : il sert Les 4 Sources et personne d'autre.

## Operating Context

- **Au bureau** : traitement des demandes, comptabilité, préparation des réunions.
- **Au téléphone, sur le domaine** : Claudy s'installe comme une app. Le réseau y manque parfois ; Aujourd'hui, l'Agenda et la Cuisine restent lisibles hors ligne, sans écriture.
- **Rythmes** : la journée (arrivées, veille), le cycle du collectif, le mois comptable, l'exercice.
- **Le Guide des 4 Sources** est le manuel interne ; un écran peut mener à sa procédure (« Voir la procédure »).
- **Par un agent IA** : les gestes métier existent aussi par le serveur MCP, avec les mêmes services que les écrans, un aperçu puis une confirmation.
- **À côté de Claudy** : Stripe (paiements en ligne), banque (fichiers CODA), Tranches de Vie (boulangerie, lecture seule), papier (fiches de bar, carnets de l'épicerie et du pain).

## Capabilities and Constraints

- **Deux interfaces cohabitent.** Chacun choisit l'ancienne ou la nouvelle. Toute la nouvelle interface passe en React (Inertia), lot par lot ; un écran porté garde son adresse et son contrôleur. Voir `docs/ecrans-react.md`.
- **Aucun écran existant n'est porté avant la validation du catalogue `/design-system` par Michael** (décision du 2026-12-21, validation pas encore actée ici).
- **Hors du passage en React** : tunnel public, portail des artisans, pages de connexion, emails.
- **Listes de choix toujours cherchables**, jamais de `<select>` nu.
- **Accès fermé par défaut** : un écran sans section déclarée est réservé aux Sourciers. La lecture seule existe et doit se voir. La Comptabilité n'est ouverte qu'au rôle Administratif, la Situation financière qu'aux Sourciers.
- **Rien ne se perd** : suppression douce et historique des modifications sur les objets qui comptent.
- **Certains gestes écrivent au client** (confirmation, pré-confirmation, refus) : l'écran le dit avant l'envoi.
- **Langues** : interne en français ; pages publiques en français, néerlandais et anglais.
- **Prix publics** affichés TVAC.
- **Pas d'app native pour l'équipe** : le web, installable, suffit.
- **Dépôt public** : aucune donnée d'exploitation (clients, montants, comptes) dans le code, les exemples ou les captures.

**Vocabulaire à garder tel quel** : Sourcier, séjour, pôle, cycle, rassemblement, porteur d'activité, veilleur·se, Pôle Accueil, pré-confirmé, note de frais, Pizza Party. Dans le Guide, l'écran dit « section » et « chapitre » (le code dit `GuideChapter` et `GuidePage`).

**Documents dépassés sur certains points** : `ISA.md`, `docs/BRIEF.md` et `docs/PRD.md` interdisent encore React, et `ISA.md` place la comptabilité formelle hors de Claudy. `CLAUDE.md` et `docs/ecrans-react.md` font foi.

## Brand Commitments

- Nom : **Claudy**, l'app des **4 Sources**. Logo dans `app/frontend/images/les-4-sources-logo-seul.png` (et sa version blanche).
- Voix : tutoiement partout, clients compris ; chaleureuse, simple, concrète. Le point médian est en usage (« veilleur·se », « revenu·e »).
- L'interface interne suit le Design System des 4 Sources, déjà en place : `app/frontend/stylesheets/ui_v2.css`, `app/frontend/components/ui`, catalogue sur `/design-system`.

## Evidence on Hand

- Catalogue du design system : `/design-system`, démos dans `app/frontend/components/design_system/`.
- Première revue du catalogue (2026-12-21, 22/40) : `.impeccable/critique/` (local, non versionné).
- Analyse d'un an de demandes reçues à l'accueil : `docs/research/2026-05-28-pole-accueil-inbox-analysis.md` (questions fréquentes, frictions, vocabulaire des clients).
- Photos du domaine, des gîtes et des espaces : `app/frontend/images/`.
- Textes publics réels : `config/locales/public.*.yml`.

Absents, à ne pas inventer : témoignages, mesures d'usage ou de satisfaction, étude auprès des utilisateurs internes.

## Product Principles

1. **L'utilisateur principal de la section décide.** La densité qui sert la compta n'est pas celle d'un Sourcier qui passe deux minutes.
2. **Faire son geste seul.** Si un écran demande une explication orale, c'est l'écran qu'il faut corriger ; la procédure est à un clic.
3. **Un fait, un endroit.** On relie, on ne ressaisit pas. Un chiffre montré est celui du grand livre ou du séjour, pas une copie.
4. **Dire ce qui va se passer, puis ce qui s'est passé.** Surtout quand un geste touche un client, de l'argent ou un exercice ; et pouvoir revenir en arrière chaque fois que c'est possible.
5. **Montrer ce qui attend une réponse.** L'app met en avant le travail à faire, pas seulement les données.

## Accessibility & Inclusion

**WCAG 2.2 niveau AA, partout**, interne et public. C'est l'exigence, pas un constat : la première revue du catalogue a relevé des écarts.

Règles maison, au-delà de la norme ou qui la précisent :

- Un statut se dit par une forme et un mot, jamais par la seule couleur.
- Cibles tactiles de 44 px.
- Le mouvement respecte `prefers-reduced-motion`.
