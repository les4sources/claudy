// L'aide d'un écran de la Comptabilité (2026-10-17), pour les écrans React :
// la même que `finance/shared/_page_guide` des vues Slim, tirée de
// `Finance::Guide::PAGES` par le contrôleur. Sur un écran d'outil (Livres,
// Michael 2026-12-22), elle tient sur UNE ligne repliée : la phrase « à quoi
// sert cette page » se lit dans le résumé, les gestes et les mots s'ouvrent.
export type GuideProps = {
  purpose: string
  steps: string[]
  terms: { word: string; definition: string }[]
} | null

export function PageGuide({ guide }: { guide: GuideProps }) {
  if (!guide) return null
  const more = guide.steps.length > 0 || guide.terms.length > 0
  if (!more) {
    return (
      <p className="ui-guide-line" data-page-guide>
        <strong>À quoi sert cette page ?</strong> {guide.purpose}
      </p>
    )
  }
  return (
    <details className="ui-guide-line" data-page-guide>
      <summary>
        <svg className="ui-disc-chev" viewBox="0 0 12 12" width="12" height="12" aria-hidden="true">
          <path d="M4 2.5 7.5 6 4 9.5" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" />
        </svg>
        <span>
          <strong>Comment faire</strong> · {guide.purpose}
        </span>
      </summary>
      <div className="ui-guide-line-b">
        {guide.steps.length > 0 && (
          <ol style={{ paddingLeft: '1.25rem', listStyle: 'decimal' }}>
            {guide.steps.map((step) => (
              <li key={step}>{step}</li>
            ))}
          </ol>
        )}
        {guide.terms.length > 0 && (
          <dl className="ui-dl">
            {guide.terms.map((term) => (
              <div key={term.word} style={{ display: 'contents' }}>
                <dt>{term.word}</dt>
                <dd>{term.definition}</dd>
              </div>
            ))}
          </dl>
        )}
      </div>
    </details>
  )
}
