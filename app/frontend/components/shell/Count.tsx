// Ce qui attend derrière une entrée ; rien quand rien n'attend.
export function Count({ value }: { value?: number | null }) {
  if (!value) return null
  return (
    <span className="ui-cnt" aria-label={`${value} à traiter`}>
      {value}
    </span>
  )
}
