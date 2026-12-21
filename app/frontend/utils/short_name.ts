import { fold } from './fold'

type Named = { name: string }

const words = (name: string) => name.trim().split(/\s+/)

// Le prénom suffit pour choisir quelqu'un (Michael, 2026-12-21). Deux
// personnes de la liste ont le même prénom : l'initiale du nom les distingue
// (« Camille D. »), et le nom entier si l'initiale ne suffit pas. Une fiche
// qui réunit deux personnes (« Romane et Thomas ») garde son nom entier.
export function shortName(person: Named, people: Named[]): string {
  const full = person.name.trim()
  const parts = words(full)
  if (parts.length === 1 || /\s(et|&)\s/i.test(full)) return full

  const sameFirst = people.filter(
    (other) => fold(other.name.trim()) !== fold(full) && fold(words(other.name)[0]) === fold(parts[0]),
  )
  if (sameFirst.length === 0) return parts[0]

  const initial = (name: string) => {
    const all = words(name)
    return all.length > 1 ? fold(all[all.length - 1])[0] : ''
  }
  if (sameFirst.some((other) => initial(other.name) === initial(full))) return full
  return `${parts[0]} ${parts[parts.length - 1][0].toUpperCase()}.`
}
