import { Money } from '../ui'

// Le solde d'un compte, en toutes lettres : « Doit 120 € » ou « En sa faveur ».
// La convention de signe du grand livre ne se devine pas.
export function Balance({ cents }: { cents: number }) {
  return (
    <span className={`ui-ma-bal${cents > 0 ? ' is-due' : cents < 0 ? ' is-credit' : ''}`}>
      <Money cents={Math.abs(cents)} strong={cents !== 0} />
      <small>{cents > 0 ? 'à régler' : cents < 0 ? 'en sa faveur' : 'à jour'}</small>
    </span>
  )
}
