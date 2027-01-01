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
