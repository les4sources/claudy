import type { DetailPart, Figure } from './types'

// Les chiffres d'une structure, un par ligne, avec ce qu'ils veulent dire
// dessous. Un montant qui a une liste derrière l'ouvre en fenêtre, un autre
// mène à son écran de Comptabilité (pour qui peut le lire).
export function Figures({ figures, onDetail }: { figures: Figure[]; onDetail?: (part: DetailPart) => void }) {
  return (
    <dl className="ui-adm-figs">
      {figures.map((figure) => (
        <div key={figure.key} data-fig={figure.key}>
          <dt>{figure.label}</dt>
          <dd>
            <Value figure={figure} onDetail={onDetail} />
            <small className={figure.stale ? 'is-stale' : undefined}>
              {figure.notes.map((note) => (
                <span key={note}>{note}</span>
              ))}
            </small>
          </dd>
        </div>
      ))}
    </dl>
  )
}

function Value({ figure, onDetail }: { figure: Figure; onDetail?: (part: DetailPart) => void }) {
  const { value, detail, url } = figure
  if (value === null) return <b className="ui-adm-na">—</b>
  const tone = [figure.negative && 'is-neg', figure.muted && 'is-muted'].filter(Boolean).join(' ')
  if (detail && onDetail) {
    return (
      <button type="button" className="ui-adm-amount" onClick={() => onDetail(detail)}>
        {value}
      </button>
    )
  }
  if (url) {
    return (
      <a className={`ui-adm-amount ${tone}`.trim()} href={url}>
        {value}
      </a>
    )
  }
  return <b className={tone || undefined}>{value}</b>
}
