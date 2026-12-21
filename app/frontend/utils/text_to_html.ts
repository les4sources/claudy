// Un texte tapé dans une zone simple, en HTML sûr : ce qui est tapé reste du
// texte, une ligne vide ouvre un paragraphe, un retour à la ligne reste un
// retour à la ligne (Michael, 2026-12-21).
const ESCAPED: Record<string, string> = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }

export const textToHtml = (text: string): string =>
  text
    .replace(/\r\n?/g, '\n')
    .replace(/[&<>"']/g, (char) => ESCAPED[char])
    .trim()
    .split(/\n[^\S\n]*\n\s*/)
    .filter(Boolean)
    .map((paragraph) => `<p>${paragraph.replace(/\n/g, '<br>')}</p>`)
    .join('')
