import { fold } from '../../utils/fold'

// Un nom avec les mots cherchés surlignés, sans casse ni accents.
export function Highlight({ text, query }: { text: string; query: string }) {
  return <>{marks(text, query).map((part, index) => (part.found ? <mark key={index} className="ui-doc-mark">{part.text}</mark> : part.text))}</>
}

export function marks(text: string, query: string): { text: string; found: boolean }[] {
  const letters = Array.from(text.normalize('NFC'))
  // Une lettre pliée peut changer de longueur : on
  // garde, pour chaque caractère plié, la lettre d’où il vient.
  const origin: number[] = []
  let folded = ''
  letters.forEach((letter, index) => {
    const plain = fold(letter)
    folded += plain
    for (let i = 0; i < plain.length; i += 1) origin.push(index)
  })
  const found = new Set<number>()
  for (const word of fold(query).split(/\s+/).filter(Boolean)) {
    for (let at = folded.indexOf(word); at >= 0; at = folded.indexOf(word, at + word.length)) {
      for (let i = at; i < at + word.length; i += 1) found.add(origin[i])
    }
  }
  const parts: { text: string; found: boolean }[] = []
  letters.forEach((letter, index) => {
    const last = parts.at(-1)
    if (last && last.found === found.has(index)) last.text += letter
    else parts.push({ text: letter, found: found.has(index) })
  })
  return parts
}
