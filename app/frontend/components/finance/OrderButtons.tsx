import { ActionButton } from '../ui'

// Ranger une liste dont l'ordre compte (les motifs de caisse, les règles
// d'affectation) : monter ou descendre d'un cran. La première ligne ne monte
// pas, la dernière ne descend pas.
export function OrderButtons({ name, href, first, last }: { name: string; href: string; first: boolean; last: boolean }) {
  return (
    <div className="ui-bk-gestures is-line ui-bk-start">
      {!first && (
        <ActionButton iconOnly small icon="up" href={href} data={{ direction: 'up' }}>
          {`Monter « ${name} »`}
        </ActionButton>
      )}
      {!last && (
        <ActionButton iconOnly small icon="down" href={href} data={{ direction: 'down' }}>
          {`Descendre « ${name} »`}
        </ActionButton>
      )}
    </div>
  )
}
