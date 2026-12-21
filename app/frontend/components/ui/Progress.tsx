// Avancement. `ProgressBar` : une part d'un tout (12 actions faites sur 20,
// 340 € reçus sur 500), avec sa phrase. `Steps` : des étapes, faites, en
// cours, à venir (le cycle, un dossier en 4 temps).
export function ProgressBar({
  value,
  max,
  label,
  text,
  tone = 'green',
}: {
  value: number
  max: number
  label: string
  text?: string
  tone?: 'green' | 'yellow' | 'red'
}) {
  const pct = max > 0 ? Math.min(100, Math.max(0, (value / max) * 100)) : 0
  return (
    <div className="ui-progress">
      <span
        className={`ui-bar ui-bar-l is-${tone}`}
        role="progressbar"
        aria-label={label}
        aria-valuemin={0}
        aria-valuemax={max}
        aria-valuenow={value}
      >
        <i style={{ width: `${pct}%` }} />
      </span>
      {text && <span className="ui-progress-t">{text}</span>}
    </div>
  )
}

export type Step = { label: string; state: 'done' | 'now' | 'todo' }

export function Steps({ steps, label }: { steps: Step[]; label: string }) {
  return (
    <ol className="ui-steps" aria-label={label}>
      {steps.map((step) => (
        <li key={step.label} className={`is-${step.state}`} aria-current={step.state === 'now' ? 'step' : undefined}>
          <i aria-hidden="true" />
          <span>{step.label}</span>
          <span className="ui-sr">{step.state === 'done' ? ' (fait)' : step.state === 'now' ? ' (en cours)' : ' (à venir)'}</span>
        </li>
      ))}
    </ol>
  )
}
