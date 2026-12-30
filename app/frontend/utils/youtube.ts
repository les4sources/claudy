import { Extension, mergeAttributes, Node, type Editor, type MarkdownToken } from '@tiptap/core'
import { Paragraph as PlainParagraph } from '@tiptap/extension-paragraph'

// Une vidéo YouTube dans l'éditeur (Michael, 2026-12-30). En Markdown, c'est
// l'adresse de la vidéo, seule sur son paragraphe : le texte reste lisible
// partout, et le serveur en fait un lecteur (`Guide::Markdown#embed_videos`).
// Une adresse au milieu d'une phrase ou dans une liste reste un simple lien.
//
// Les mêmes adresses que `Event::YOUTUBE_ID_PATTERN`.
const ADDRESS = /^https?:\/\/(?:(?:www|m)\.)?(?:youtube\.com\/(?:watch\?(?:[^#\s]*&)?v=|shorts\/|embed\/|live\/)|youtu\.be\/)([\w-]{11})(?:[?&#/]\S*)?$/

export const youtubeId = (address: string): string | null => ADDRESS.exec(address.trim())?.[1] ?? null

// À la lecture du Markdown : ces deux extensions passent avant celles de
// Tiptap (d'où la priorité) et lui rendent la main avec une liste vide. Le
// nœud lui-même garde une priorité ordinaire, sinon il deviendrait le bloc
// par défaut à la place du paragraphe.
type Paragraph = MarkdownToken & { listed?: boolean }

const VideoParagraph = Extension.create({
  name: 'youtubeParagraph',
  priority: 1100,
  markdownTokenName: 'paragraph',
  parseMarkdown(token: Paragraph) {
    const url = (token.raw ?? '').trim()
    return !token.listed && youtubeId(url) ? { type: 'youtubeVideo', attrs: { url } } : []
  },
  // Le premier inscrit sous « paragraph » écrit aussi les paragraphes : comme Tiptap.
  renderMarkdown: PlainParagraph.config.renderMarkdown,
})

// Une ligne de liste commence toujours par du texte : l'adresse y reste un lien.
const ListedParagraph = Extension.create({
  name: 'youtubeListed',
  priority: 1100,
  markdownTokenName: 'list',
  parseMarkdown(token) {
    token.items?.forEach((item: MarkdownToken) => item.tokens?.forEach((child: Paragraph) => (child.listed = true)))
    return []
  },
})

export const YoutubeVideo = Node.create({
  name: 'youtubeVideo',
  group: 'block',
  atom: true,
  draggable: true,

  addExtensions() {
    return [VideoParagraph, ListedParagraph]
  },

  addAttributes() {
    return {
      url: {
        default: '',
        parseHTML: (element) => element.getAttribute('data-youtube'),
        renderHTML: (attributes) => ({ 'data-youtube': attributes.url }),
      },
    }
  },

  parseHTML() {
    return [{ tag: 'div[data-youtube]', getAttrs: (element) => (youtubeId(element.getAttribute('data-youtube') ?? '') ? null : false) }]
  },

  renderHTML({ node, HTMLAttributes }) {
    return [
      'div',
      mergeAttributes(HTMLAttributes, { class: 'guide-video' }),
      [
        'iframe',
        {
          src: `https://www.youtube-nocookie.com/embed/${youtubeId(node.attrs.url)}`,
          title: 'Vidéo YouTube',
          loading: 'lazy',
          tabindex: '-1',
          referrerpolicy: 'strict-origin-when-cross-origin',
        },
      ],
    ]
  },

  renderText({ node }) {
    return node.attrs.url
  },

  renderMarkdown(node) {
    return node.attrs?.url ?? ''
  },

  // L'adresse tapée ou collée seule sur sa ligne, puis Entrée : la vidéo.
  addKeyboardShortcuts() {
    return {
      Enter: ({ editor }) => {
        const { $from, empty } = editor.state.selection
        return empty && $from.parentOffset === $from.parent.content.size && insertVideo(editor, $from.parent.textContent)
      },
    }
  },
})

// Remplace le paragraphe où est le curseur par la vidéo, et continue dessous.
// `false` : ce n'est pas l'adresse d'une vidéo, ou pas un paragraphe du texte.
export function insertVideo(editor: Editor, address: string): boolean {
  const { $from } = editor.state.selection
  if (!youtubeId(address) || $from.depth !== 1 || $from.parent.type.name !== 'paragraph') return false
  const from = $from.before()
  return editor
    .chain()
    .insertContentAt({ from, to: $from.after() }, [{ type: 'youtubeVideo', attrs: { url: address.trim() } }, { type: 'paragraph' }])
    .setTextSelection(from + 2)
    .focus()
    .run()
}
