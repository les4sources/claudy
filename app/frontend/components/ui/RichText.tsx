import { useEffect, useRef } from 'react'

// Texte riche d'Action Text dans un écran React.
//
// `RichTextView` affiche le HTML déjà ASSAINI côté Rails (`rich_text.to_s`,
// qui passe par `render_action_text_content`) : jamais un texte brut venu
// d'ailleurs.
export function RichTextView({ html, className }: { html: string; className?: string }) {
  return <div className={['gm-rich', className].filter(Boolean).join(' ')} dangerouslySetInnerHTML={{ __html: html }} />
}

type EditorProps = {
  initialHtml: string | null
  onChange: (html: string) => void
  label: string
  placeholder?: string
  // Sans ces deux adresses, l'éditeur ne prend que du texte : ni image ni
  // fichier, au bouton, au collage comme au glisser.
  directUploadUrl?: string
  blobUrlTemplate?: string
  autofocus?: boolean
  // Hauteur minimale de la zone d'écriture (variable CSS de Lexxy).
  rows?: string
  // Une note courte : gras, italique, barré, souligné et liste à puces, rien
  // d'autre (Michael, 2026-12-30). Un fichier déjà dans la note y reste.
  simple?: boolean
  className?: string
}

// L'éditeur Lexxy (`<lexxy-editor>`, chargé par application.js) monté à la
// main : sa propriété `value` exige un éditeur déjà connecté, ce que React ne
// garantit pas en posant ses props. On crée donc l'élément avec sa valeur de
// départ en ATTRIBUT, puis on écoute `lexxy:change`. Le contenu initial n'est
// lu qu'au montage : pour repartir d'un autre texte, changer la `key`.
export function RichTextEditor({
  initialHtml,
  onChange,
  label,
  placeholder,
  directUploadUrl,
  blobUrlTemplate,
  autofocus = false,
  rows = '10rem',
  simple = false,
  className,
}: EditorProps) {
  const host = useRef<HTMLDivElement>(null)
  const changeRef = useRef(onChange)
  changeRef.current = onChange

  useEffect(() => {
    const container = host.current
    if (!container) return
    const editor = document.createElement('lexxy-editor') as HTMLElement & { value: string }
    // Les styles de contenu de Lexxy (listes, titres, citations) ne
    // s'appliquent que sous `.lexxy-content`, comme sur les éditeurs Slim.
    editor.classList.add('lexxy-content')
    editor.setAttribute('value', initialHtml ?? '')
    editor.setAttribute('aria-label', label)
    if (placeholder) editor.setAttribute('placeholder', placeholder)
    if (autofocus) editor.setAttribute('autofocus', '')
    const files = !simple || initialHtml?.includes('<action-text-attachment')
    if (files && directUploadUrl && blobUrlTemplate) {
      editor.dataset.directUploadUrl = directUploadUrl
      editor.dataset.blobUrlTemplate = blobUrlTemplate
    } else {
      editor.setAttribute('attachments', 'false')
    }
    editor.style.setProperty('--lexxy-editor-rows', rows)
    const handle = () => changeRef.current(editor.value)
    editor.addEventListener('lexxy:change', handle)
    container.appendChild(editor)
    return () => {
      editor.removeEventListener('lexxy:change', handle)
      editor.remove()
    }
    // Monté une fois : le texte de départ ne doit pas écraser la frappe.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  return <div ref={host} className={['gm-editor', simple && 'is-simple', className].filter(Boolean).join(' ')} />
}
