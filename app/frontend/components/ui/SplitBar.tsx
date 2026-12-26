export type SplitTone = 'green' | 'yellow' | 'blue' | 'grey' | 'striped'
export type SplitSegment = { label: string; value: number; text: string; tone: SplitTone }

// Un tout RÉPARTI entre plusieurs issues (heures faites, reportées,
// abandonnées, encore en jeu). La légende dit chaque part en toutes lettres :
// la couleur ne porte jamais seule l'information. Sans légende (`legend={false}`,
// dans une ligne serrée), les mots restent lus par les lecteurs d'écran.
// Pour UNE part d'un tout, c'est `ProgressBar`.
export function SplitBar({ label, segments, legend = true }: { label: string; segments: SplitSegment[]; legend?: boolean }) {
  const shown = segments.filter((segment) => segment.value > 0)
  return (
    <div className="ui-splitbar-w">
      <div className="ui-splitbar" role="img" aria-label={`${label} : ${shown.map((segment) => `${segment.label} ${segment.text}`).join(', ') || 'rien'}`}>
        {shown.map((segment) => (
          <i key={segment.label} className={`ui-split-${segment.tone}`} style={{ flex: segment.value }} />
        ))}
      </div>
      {legend && shown.length > 0 && (
        <ul className="ui-split-l">
          {shown.map((segment) => (
            <li key={segment.label}>
              <span className={`ui-swatch ui-split-${segment.tone}`} aria-hidden="true" />
              {segment.label} <strong>{segment.text}</strong>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
