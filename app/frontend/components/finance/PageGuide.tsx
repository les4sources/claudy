import { Disclosure, Notice } from '../ui'

// L'aide d'un écran de la Comptabilité (2026-10-17), pour les écrans React :
// la même que `finance/shared/_page_guide` des vues Slim, tirée de
// `Finance::Guide::PAGES` par le contrôleur. La phrase « à quoi sert cette
// page » se lit toujours ; les gestes et les mots s'ouvrent à la demande.
export type GuideProps = {
  purpose: string
  steps: string[]
  terms: { word: string; definition: string }[]
} | null

export function PageGuide({ guide }: { guide: GuideProps }) {
  if (!guide) return null
  const more = guide.steps.length > 0 || guide.terms.length > 0
  return (
    <div data-page-guide>
      <Notice title="À quoi sert cette page ?">
        <p>{guide.purpose}</p>
        {more && (
          <Disclosure summary="Comment faire">
            {guide.steps.length > 0 && (
              <ol className="ui-small" style={{ paddingLeft: '1.25rem', listStyle: 'decimal' }}>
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
          </Disclosure>
        )}
      </Notice>
    </div>
  )
}
