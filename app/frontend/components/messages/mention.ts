import { Node } from '@tiptap/core'

// Une mention dans l'éditeur : un bloc d'un seul tenant, écrit comme
// `Chat::Html` l'attend (`data-u` = le compte, ou « all » pour tout le canal).
export const Mention = Node.create({
  name: 'mention',
  group: 'inline',
  inline: true,
  atom: true,
  selectable: false,
  addAttributes: () => ({
    user: { default: null, parseHTML: (element: HTMLElement) => element.getAttribute('data-u'), renderHTML: ({ user }) => ({ 'data-u': user as string }) },
    name: { default: '', parseHTML: (element: HTMLElement) => (element.textContent ?? '').replace(/^@/, ''), renderHTML: () => ({}) },
  }),
  parseHTML: () => [{ tag: 'span[data-u]' }],
  renderHTML: ({ node, HTMLAttributes }) => ['span', { ...HTMLAttributes, class: 'mg-at' }, `@${String(node.attrs.name)}`],
  renderText: ({ node }) => `@${String(node.attrs.name)}`,
})
