// Lexxy en français (Michael, 2026-12-21). Lexxy 0.9 n'a pas de traduction :
// ses libellés sont écrits en anglais dans son code. On les remplace à l'écran,
// dans SES commandes seulement (barre d'outils, outils de tableau, pièces
// jointes), jamais dans le texte que la personne écrit. Chargé une fois par
// application.js : vaut pour les éditeurs des vues Slim et des écrans React.
// Un libellé ajouté par une mise à jour de Lexxy fait échouer lexxy_french.test.ts.
export const FRENCH: Record<string, string> = {
  'Add images and video': 'Ajouter des images ou une vidéo',
  'Upload files': 'Joindre des fichiers',
  Bold: 'Gras',
  Italic: 'Italique',
  Strikethrough: 'Barré',
  Underline: 'Souligné',
  'Text formatting': 'Style du texte',
  Paragraph: 'Paragraphe',
  Normal: 'Normal',
  'Large Heading': 'Grand titre',
  'Medium Heading': 'Titre moyen',
  'Small Heading': 'Petit titre',
  'Clear formatting': 'Effacer la mise en forme',
  'Color highlight': 'Couleur',
  'Remove all coloring': 'Retirer les couleurs',
  Link: 'Lien',
  Unlink: 'Retirer',
  'Enter a URL…': 'Colle une adresse…',
  Quote: 'Citation',
  Code: 'Code',
  'Bullet list': 'Liste à puces',
  'Numbered list': 'Liste numérotée',
  'Insert a table': 'Insérer un tableau',
  'Insert a divider': 'Insérer une ligne de séparation',
  Undo: 'Annuler',
  Redo: 'Rétablir',
  'Show more toolbar buttons': 'Plus d’outils',
  'More toolbar buttons': 'Plus d’outils',
  'Add row': 'Ajouter une ligne',
  'Add row before': 'Ajouter une ligne avant',
  'Add row after': 'Ajouter une ligne après',
  'Toggle row style': 'Ligne d’en-tête',
  'Remove row': 'Supprimer la ligne',
  'Add column': 'Ajouter une colonne',
  'Add column before': 'Ajouter une colonne avant',
  'Add column after': 'Ajouter une colonne après',
  'Toggle column style': 'Colonne d’en-tête',
  'Remove column': 'Supprimer la colonne',
  'Delete this table?': 'Supprimer ce tableau ?',
  Remove: 'Retirer',
  'Pick a language…': 'Choisir un langage…',
  'Plain text': 'Texte simple',
  'Add caption...': 'Ajouter une légende…',
}

const PATTERNS: [RegExp, (...parts: string[]) => string][] = [
  [/^Heading (\d)$/, (_, level) => `Titre ${level}`],
  [/^(\d+|_) rows?$/, (_, count) => `${count} ligne${Number(count) > 1 ? 's' : ''}`],
  [/^(\d+|_) columns?$/, (_, count) => `${count} colonne${Number(count) > 1 ? 's' : ''}`],
  [/^Error uploading (.*)$/, (_, file) => `Échec de l’envoi : ${file === 'file' ? 'fichier' : file}`],
]

export function toFrench(text: string): string {
  const label = text.trim()
  if (Object.hasOwn(FRENCH, label)) return text.replace(label, FRENCH[label])
  for (const [pattern, write] of PATTERNS) {
    const match = label.match(pattern)
    if (match) return text.replace(label, write(...match))
  }
  return text
}

const CONTROLS =
  'lexxy-toolbar, lexxy-table-tools, lexxy-node-delete-button, lexxy-code-language-picker, .attachment--error > div, figcaption > textarea'
const ATTRIBUTES = ['title', 'aria-label', 'placeholder']

function translate(control: Element) {
  for (const element of [control, ...control.querySelectorAll('*')]) {
    for (const name of ATTRIBUTES) {
      const value = element.getAttribute(name)
      if (value && toFrench(value) !== value) element.setAttribute(name, toFrench(value))
    }
    // Le texte d'une légende appartient à la personne.
    if (element.tagName === 'TEXTAREA') continue
    for (const node of element.childNodes) {
      if (node.nodeType !== Node.TEXT_NODE || !node.nodeValue) continue
      const french = toFrench(node.nodeValue)
      if (french !== node.nodeValue) node.nodeValue = french
    }
  }
}

export function speakFrench(editor: Element) {
  editor.querySelectorAll(CONTROLS).forEach(translate)
  // Lexxy écrit encore après coup (titres, nombre de lignes, légendes) ;
  // réécrire un libellé déjà traduit ne change rien, donc pas de boucle.
  new MutationObserver((records) => {
    const touched = new Set<Element>()
    for (const { target, addedNodes } of records) {
      const element = target instanceof Element ? target : target.parentElement
      const control = element?.closest(CONTROLS)
      if (control) touched.add(control)
      else
        for (const node of addedNodes) {
          if (!(node instanceof Element)) continue
          if (node.matches(CONTROLS)) touched.add(node)
          node.querySelectorAll(CONTROLS).forEach((found) => touched.add(found))
        }
    }
    touched.forEach(translate)
  }).observe(editor, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: ATTRIBUTES })
}

const known = new WeakSet<Element>()

export function startLexxyFrench() {
  document.addEventListener('lexxy:initialize', (event) => {
    const editor = event.target
    if (!(editor instanceof Element) || known.has(editor)) return
    known.add(editor)
    speakFrench(editor)
  })
}
