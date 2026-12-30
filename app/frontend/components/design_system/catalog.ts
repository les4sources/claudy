// Le catalogue : une entrée par bloc, dans l'ordre du menu. Un bloc qui sert
// sur deux écrans entre ici, avec ses variantes et ses états ; jamais de
// copie dans une page.
import { CalendarDemo } from './demos/calendar'
import { AvatarsDemo, GalleryDemo, MoneyDemo, PaginationDemo, ProgressDemo, RowsDemo, StatesDemo, StatusDemo, TablesDemo } from './demos/data'
import { ButtonsDemo, CopyDemo, CheckDemo, GesturesDemo, MenuDemo, SelectionDemo } from './demos/actions'
import { DialogsDemo, MessagesDemo, NoticesDemo, TooltipsDemo } from './demos/feedback'
import { FieldsDemo, FormDemo, PeopleDemo, RichTextDemo, SelectDemo } from './demos/forms'
import { Colors, Pictograms, Typography } from './demos/foundations'
import { Cards, DisclosureDemo, FactsDemo, Header, StatsDemo, TabsDemo } from './demos/layout'
import { FiltersDemo, ThreadDemo } from './demos/navigation'
import type { DsEntry, DsGroup } from './types'

export const GROUPS: DsGroup[] = ['Fondations', 'Mise en page', 'Formulaires', 'Données', 'Actions', 'Retours', 'Navigation']

export const CATALOG: DsEntry[] = [
  { slug: 'couleurs', group: 'Fondations', title: 'Couleurs', summary: 'Les jetons --ui-* : teal, papier, encres, signaux, et leur contraste.', components: [], Demo: Colors },
  { slug: 'typographie', group: 'Fondations', title: 'Typographie', summary: 'Averia parle, Be Vietnam Pro travaille : titres, phrase, texte, chiffres.', components: ['Code'], Demo: Typography },
  { slug: 'pictogrammes', group: 'Fondations', title: 'Pictogrammes', summary: 'Tous les pictogrammes de l’app.', components: ['Icon'], Demo: Pictograms },

  { slug: 'en-tete', group: 'Mise en page', title: 'En-tête de page', summary: 'Fil d’Ariane, titre, phrase, actions.', replaces: 'layouts/components/page_header (249 écrans)', components: ['PageHeader'], Demo: Header },
  { slug: 'cartes', group: 'Mise en page', title: 'Cartes', summary: 'Un bloc de page titré, avec son compteur et son lien de pied.', replaces: 'section.ui-card, blocs bg-white shadow', components: ['Card'], Demo: Cards },
  { slug: 'onglets', group: 'Mise en page', title: 'Onglets et vues', summary: 'Onglets de page (parties d’un écran) et pastilles de vue (Segmented).', replaces: 'kitchen/settings_tabs, onglets écrits à la main (13 écrans)', components: ['Tabs', 'Segmented'], Demo: TabsDemo },
  { slug: 'fiche', group: 'Mise en page', title: 'Fiche', summary: 'Libellé → valeur, une valeur absente se dit.', replaces: 'dl/dt/dd à la main (54 écrans)', components: ['Facts'], Demo: FactsDemo },
  { slug: 'chiffres-cles', group: 'Mise en page', title: 'Chiffres clés', summary: 'Tuiles de chiffres avec leur tendance.', replaces: 'site_stats/kpi, ui-acc-stat, ui-adm-figs, ui-mo (~15 écrans)', components: ['Stats', 'Stat'], Demo: StatsDemo },
  { slug: 'repli', group: 'Mise en page', title: 'Repli', summary: 'Ce qui sert rarement reste fermé.', replaces: '« voir plus » et details écrits à la main (5 écrans)', components: ['Disclosure'], Demo: DisclosureDemo },

  { slug: 'champs', group: 'Formulaires', title: 'Champs', summary: 'Texte, montant, date, période, texte long, case, choix en pastilles, fichier ; aide et erreur.', replaces: 'TailwindFormBuilder, champs écrits à la main', components: ['TextField', 'MoneyField', 'DateField', 'DateRangeField', 'TextArea', 'CheckboxField', 'ChoiceField', 'MultiChoiceField', 'FileField'], Demo: FieldsDemo },
  { slug: 'liste-cherchable', group: 'Formulaires', title: 'Liste cherchable', summary: 'Toute liste de choix, cherchable sans casse ni accents.', replaces: 'contrôleur Stimulus searchable-select (157 écrans)', components: ['SearchableSelect'], Demo: SelectDemo },
  { slug: 'formulaire', group: 'Formulaires', title: 'Formulaire complet', summary: 'Sections, résumé des erreurs, envoi à Rails pour de vrai.', replaces: 'form_with + finance/shared/form_errors (215 écrans)', components: ['FormSection', 'FormErrors', 'FormActions', 'UnsavedGuard'], Demo: FormDemo },
  { slug: 'personnes', group: 'Formulaires', title: 'Choisir des personnes', summary: 'Une ou plusieurs personnes, en pastilles avec avatar.', components: ['PeoplePicker'], Demo: PeopleDemo },
  { slug: 'texte-riche', group: 'Formulaires', title: 'Texte riche', summary: 'L’éditeur Lexxy et la lecture d’un texte riche.', replaces: 'rich_textarea, Action Text', components: ['RichTextEditor', 'RichTextView'], Demo: RichTextDemo },

  { slug: 'tableaux', group: 'Données', title: 'Tableaux', summary: 'Tri par Rails, totaux, actions par ligne, carte sur téléphone.', replaces: 'table + stacked-table (127 écrans)', components: ['Table'], Demo: TablesDemo },
  { slug: 'lignes', group: 'Données', title: 'Lignes', summary: 'Une liste légère : pictogramme, titre, sous-lignes, statut.', components: ['Rows', 'Row'], Demo: RowsDemo },
  { slug: 'calendrier', group: 'Données', title: 'Calendrier du mois', summary: 'Un mois en grand : ce qui dure traverse les jours, le jour choisi s’ouvre dessous.', components: ['MonthCalendar'], Demo: CalendarDemo },
  { slug: 'statuts', group: 'Données', title: 'Statuts et étiquettes', summary: 'Un état = une forme et un mot ; une catégorie = une étiquette.', replaces: '42 helpers *_badge (114 écrans)', components: ['Status', 'Badge'], Demo: StatusDemo },
  { slug: 'montants', group: 'Données', title: 'Montants', summary: '« 1 234,50 € », signe et couleur d’entrée ou de sortie ; une somme s’ouvre sur ce qui la compose.', replaces: 'number_to_currency éparpillé (71 écrans)', components: ['Money', 'Amount'], Demo: MoneyDemo },
  { slug: 'avatars', group: 'Données', title: 'Avatars', summary: 'Photo ou initiales, toujours ronds ; piles.', components: ['Avatar', 'AvatarStack'], Demo: AvatarsDemo },
  { slug: 'etats', group: 'Données', title: 'Vide, chargement, erreur', summary: 'Ce qu’on montre quand il n’y a rien, pas encore, ou un souci.', replaces: '« Aucun… » écrit à la main (204 écrans)', components: ['Empty', 'Skeleton', 'Notice'], Demo: StatesDemo },
  { slug: 'pagination', group: 'Données', title: 'Pagination', summary: 'Les pages d’une longue liste, chacune une adresse.', replaces: 'pagy / will_paginate (7 écrans)', components: ['Pagination'], Demo: PaginationDemo },
  { slug: 'avancement', group: 'Données', title: 'Avancement', summary: 'Barre d’une part d’un tout, répartition, étapes.', replaces: 'ui-bar, ui-prog (5 écrans)', components: ['ProgressBar', 'SplitBar', 'Steps'], Demo: ProgressDemo },
  { slug: 'galerie', group: 'Données', title: 'Galerie', summary: 'Photos et vidéos en vignettes, une en grand.', replaces: 'galeries de la carte et des plantes (4 écrans)', components: ['Gallery'], Demo: GalleryDemo },

  { slug: 'boutons', group: 'Actions', title: 'Boutons', summary: 'Principal, contour, discret, danger ; tailles et bouton-icône.', components: ['Button', 'IconButton'], Demo: ButtonsDemo },
  { slug: 'gestes', group: 'Actions', title: 'Gestes', summary: 'Un bouton qui envoie tout de suite, confirmé ou réversible.', replaces: 'button_to + turbo_confirm + undo-toast (120 écrans)', components: ['ActionButton', 'Toast'], Demo: GesturesDemo },
  { slug: 'menu', group: 'Actions', title: 'Menu ⋯', summary: 'Les actions rares d’une ligne ou d’une carte.', components: ['Menu'], Demo: MenuDemo },
  { slug: 'a-cocher', group: 'Actions', title: 'À cocher', summary: 'La case ronde d’une chose à faire : cocher l’enregistre tout de suite.', replaces: 'ui-check (projets, actions)', components: ['Check'], Demo: CheckDemo },
  { slug: 'selection', group: 'Actions', title: 'Barre de sélection', summary: 'Ce qu’on a coché, et ce qu’on peut en faire d’un coup.', replaces: 'barre de fusion du calendrier et de la fiche client', components: ['SelectionBar'], Demo: SelectionDemo },
  { slug: 'copier', group: 'Actions', title: 'Copier', summary: 'Un lien, un code, d’un clic.', replaces: 'clipboard écrit à la main (6 écrans)', components: ['CopyButton'], Demo: CopyDemo },

  { slug: 'messages', group: 'Retours', title: 'Messages', summary: 'La réponse après un geste : en tête de page ou en bas d’écran.', replaces: 'shared/messages, undo-toast', components: ['Flash', 'Toast'], Demo: MessagesDemo },
  { slug: 'encarts', group: 'Retours', title: 'Encarts', summary: 'Aide, point d’attention, succès, blocage, dans la page.', replaces: 'boîtes bg-yellow-50 / bg-red-50 à la main', components: ['Notice'], Demo: NoticesDemo },
  { slug: 'fenetres', group: 'Retours', title: 'Fenêtres', summary: 'Panneau à droite, fenêtre centrée, confirmation.', replaces: 'modale Turbo (layout « modal »), turbo_confirm', components: ['Dialog', 'Confirm', 'FullScreen'], Demo: DialogsDemo },
  { slug: 'infobulles', group: 'Retours', title: 'Infobulles', summary: 'Une précision au survol et au clavier ; un terme expliqué.', replaces: 'title= et infobulles maison (11 écrans)', components: ['Tooltip', 'Term'], Demo: TooltipsDemo },

  { slug: 'filtres', group: 'Navigation', title: 'Filtres', summary: 'Recherche, pastilles, cases, filtres actifs : tout dans l’adresse.', replaces: 'auto-submit, finance/shared/entity_filter (27 écrans)', components: ['FilterBar', 'SearchFilter', 'ChipFilter', 'ActiveFilters'], Demo: FiltersDemo },
  { slug: 'discussion', group: 'Navigation', title: 'Fil de discussion', summary: 'Les messages sous une fiche, et la zone pour écrire.', replaces: 'Comments::ThreadComponent (12 écrans)', components: ['Thread'], Demo: ThreadDemo },
]

export function findEntry(slug: string | null) {
  return slug ? CATALOG.find((entry) => entry.slug === slug) ?? null : null
}
