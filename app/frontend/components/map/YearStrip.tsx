export type StripMonth = { number: number; name: string; abbr: string; count: number }

// L'année en douze cases : combien de choses chaque mois, celui qui court cerclé.
// Une case ouvre son mois dessous.
export function YearStrip({
  label,
  months,
  noun,
  current,
  chosen,
  onChoose,
}: {
  label: string
  months: StripMonth[]
  noun: string
  current: number
  chosen: number | null
  onChoose: (month: number) => void
}) {
  return (
    <div className="ui-mp-year" role="group" aria-label={label}>
      {months.map(({ number, name, abbr, count }) => (
        <button
          key={number}
          type="button"
          className={['ui-mp-month', number === current && 'is-now', count === 0 && 'is-empty'].filter(Boolean).join(' ')}
          aria-pressed={number === chosen}
          aria-label={`${name}${number === current ? ', ce mois-ci' : ''} : ${count} ${noun}${count > 1 ? 's' : ''}`}
          onClick={() => onChoose(number)}
        >
          <span>{abbr}</span>
          <b>{count}</b>
        </button>
      ))}
    </div>
  )
}
