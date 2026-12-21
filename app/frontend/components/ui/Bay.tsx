// La fenêtre du logo des 4 Sources, le signe de la nouvelle interface (choix
// de Michael, 2026-12-21) : le soir, à la ferme, une fenêtre allumée dit que
// quelqu'un attend. Une vitre jaune par chose qui attend une réponse, quatre au
// plus. Toujours doublée d'un texte : la fenêtre elle-même est muette.
// `wentOut` : les vitres qui viennent de s'éteindre pour de bon (`useWentOut`),
// leur lumière baisse au lieu de se couper.
const PANES = [
  'M10 170C10 90 62 22 146 .5c7-1.500 14 4.500 13 11.500C150 110 105 200 28 263c-8 6-18 2-18-8Z',
  'M222 .5C305 20 360 90 360 170v92c0 8-7 13-14 11-71-23-141-27-216-20-11 1-16-10-9-18C172 168 202 95 209 12c0-8 6-13 13-11.500Z',
  'M10 342c0-5 3-9 8-11 67-30 142-36 218-30 9 1 12 9 8 17-26 54-34 112-31 171 0 7-4 11-11 11H22c-7 0-12-4-12-11Z',
  'M303 317c2-3 5-4 9-3l40 12c5 2 8 6 8 12v150c0 8-5 12-12 12h-73c-8 0-13-4-13-12-2-63 10-120 41-171Z',
]

export function Bay({ lit = 0, wentOut = 0 }: { lit?: number; wentOut?: number }) {
  return (
    <svg className="ui-bay" viewBox="0 0 370 500" aria-hidden="true">
      {PANES.map((d, index) => (
        <path key={d} d={d} className={index < lit ? 'is-lit' : index < wentOut ? 'is-out' : undefined} />
      ))}
    </svg>
  )
}
