// Le texte d'un chapitre : HTML rendu par `Guide::Markdown` (CommonMark, HTML
// brut interdit), jamais un texte venu d'ailleurs.
export function GuideText({ html }: { html: string }) {
  return (
    <div
      className="guide-content prose prose-stone max-w-none prose-headings:font-semibold prose-a:text-emerald-700 prose-img:rounded-lg prose-img:shadow-sm"
      dangerouslySetInnerHTML={{ __html: html }}
    />
  )
}
