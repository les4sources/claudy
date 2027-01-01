// La maison des gîtes : un étage plein est réservé, un étage en pointillé ne
// l'est pas. La Hulotte sous le toit, la Chevêche au rez ; le Grand-Duc, c'est
// tout (Michael, 2027-01-01). Le nom du gîte est toujours écrit à côté.
export function House({ floors }: { floors: boolean[] }) {
  const [top, ...below] = floors
  const height = 7
  return (
    <svg className="ui-house" viewBox={`0 0 30 ${22 + below.length * 10}`} aria-hidden="true">
      <path className={top ? 'is-on' : undefined} d="M15 2 27 11v9.5H3V11z" />
      {below.map((taken, index) => (
        <path key={index} className={taken ? 'is-on' : undefined} d={`M3 ${23.5 + index * 10}h24v${height}H3z`} />
      ))}
    </svg>
  )
}

// Les deux salles côte à côte, la petite puis la grande : même règle, pleine =
// réservée, en pointillé = pas réservée.
export function Halls({ halls: [small, large] }: { halls: boolean[] }) {
  return (
    <svg className="ui-house" viewBox="0 0 30 26" aria-hidden="true">
      <path className={small ? 'is-on' : undefined} d="M6.5 11.5 11 15v8.5H2V15z" />
      <path className={large ? 'is-on' : undefined} d="M21 2.5 28.5 9v14.5h-15V9z" />
    </svg>
  )
}

// La Tiny house, sur ses roues.
export function Tiny() {
  return (
    <svg className="ui-house" viewBox="0 0 30 26" aria-hidden="true">
      <path className="is-on" d="M15 2.5 27 9.5v9H3v-9z" />
      <circle className="is-on" cx="9" cy="22.5" r="1.9" />
      <circle className="is-on" cx="21" cy="22.5" r="1.9" />
    </svg>
  )
}
