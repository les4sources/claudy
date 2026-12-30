import type { Message } from './types'

// Les mots et les dates de la messagerie.
const F = (options: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat('fr-BE', options)
const capital = (text: string) => text.replace(/^./, (letter) => letter.toUpperCase())

export const hm = (at: number) => F({ hour: 'numeric', minute: '2-digit' }).format(at)
export const midnight = (at: number) => new Date(at).setHours(0, 0, 0, 0)
export const daysAgo = (at: number) => Math.round((midnight(Date.now()) - midnight(at)) / 864e5)
const day = (at: number, options: Intl.DateTimeFormatOptions) =>
  F(new Date(at).getFullYear() === new Date().getFullYear() ? options : { ...options, year: 'numeric' }).format(at).replace(/\b1 (?=\p{L})/u, '1er ')

export function dayName(at: number): string {
  const days = daysAgo(at)
  if (days <= 0) return 'Aujourd’hui'
  return days === 1 ? 'Hier' : capital(day(at, { weekday: 'long', day: 'numeric', month: 'long' }))
}

export function when(at: number): string {
  const days = daysAgo(at)
  if (days <= 0) return hm(at)
  return days === 1 ? `hier à ${hm(at)}` : `${day(at, { day: 'numeric', month: 'short' })} à ${hm(at)}`
}

export const plural = (count: number, word: string) => `${count} ${word}${count > 1 ? 's' : ''}`

export const fold = (text: string) => text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()

export const fileSize = (bytes: number) => (bytes > 1e6 ? `${(bytes / 1e6).toFixed(1).replace('.', ',')} Mo` : `${Math.max(1, Math.round(bytes / 1e3))} Ko`)

// Ce qu'on lit d'un message dans un toast.
export const gist = (message: Message) => message.text || (message.files[0] ? { image: 'Une photo', video: 'Une vidéo', pdf: 'Un document', doc: 'Un document' }[message.files[0].kind] : '')

// Un ou quelques emojis seuls s'affichent en grand.
export const lone = (html: string) => /^<p>(\p{Extended_Pictographic}|\p{Emoji_Component}|\s){1,9}<\/p>$/u.test(html) && !/\d/.test(html)

// Le HTML vient de `Chat::Html`, qui ne laisse passer que ses propres balises.
export function rich(html: string, me: number, edited: boolean): string {
  const mine = html.replaceAll(`class="mg-at" data-u="${me}"`, `class="mg-at mg-me" data-u="${me}"`).replaceAll('class="mg-at" data-u="all"', 'class="mg-at mg-me" data-u="all"')
  return edited ? mine.replace(/(<\/p>)?$/, ' <span class="mg-ed-t">(modifié)</span>$1') : mine
}

export const plain = (html: string) => {
  const box = new DOMParser().parseFromString(html.replace(/<\/(p|li|pre|blockquote)>|<br>/g, ' '), 'text/html')
  return (box.body.textContent ?? '').replace(/\s+/g, ' ').trim()
}
