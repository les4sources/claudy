import { shortName } from '../../utils/short_name'
import type { Author } from './types'

export const countOf = (count: number, one: string, many: string) => `${count} ${count > 1 ? many : one}`

// « Alice, Bruno et toi », la personne qui regarde en dernier.
export function namesOf(people: { name: string; me?: boolean }[]): string {
  const names = [...people.filter(({ me }) => !me).map((person) => shortName(person, people)), ...(people.some(({ me }) => me) ? ['toi'] : [])]
  return names.length > 1 ? `${names.slice(0, -1).join(', ')} et ${names[names.length - 1]}` : (names[0] ?? '')
}

export const authorName = (who: Author) => (who.me ? 'Toi' : shortName(who, []))

// « a ajouté la tâche » devient « Tu as ajouté la tâche ».
export const told = (who: Author, verb: string) => (who.me ? `Tu as ${verb.replace(/^a /, '')}` : verb)
