// LE BANQUET, image par image : `render(t)` dessine l'instant `t` (secondes
// depuis le début de la chanson), sans rien retenir d'une image à l'autre. On
// peut donc l'arrêter, le reprendre ou n'en montrer qu'un instant (mouvement
// réduit). Hors de React : une centaine d'éléments bougent à chaque image.
import type { AvatarPerson } from '../../ui'
import { TOQUE, body, hand, plate, rays, rope, table, vegetable } from './drawings'
import type { Cue } from './song'

export type Guests = { cooks: AvatarPerson[]; guests: AvatarPerson[] }

const { sin, cos, PI, abs, max, min, floor, ceil, exp } = Math
const clamp = (value: number, low = 0, high = 1) => max(low, min(high, value))
const ease = (x: number) => 1 - (1 - clamp(x)) ** 3
const overshoot = (x: number) => {
  const left = clamp(x) - 1
  return 1 + 2.7 * left ** 3 + 1.7 * left * left
}
const swing = (x: number) => (x <= 0 ? 0 : 1 - exp(-6 * x) * cos(11 * x))
// Un hasard qui donne toujours la même image pour le même instant.
const chance = (seed: number) => {
  const value = sin(seed * 127.1 + 3.7) * 43758.5
  return value - floor(value)
}

const BODIES = ['#e8603c', '#00a96d', '#5b83d6', '#ffffff', '#8a4508']
const FLAGS = ['#224246', '#e8603c', '#00744b', '#3a63b8']
const CONFETTI = ['#ffffff', '#e8603c', '#224246', '#00a96d', '#5b83d6']
const HOP_S = 0.6

export const firstName = (person: AvatarPerson) => person.name.trim().split(/\s+/)[0]

// « Merci Steph ! », « Merci Steph et Eline ! », « Merci Steph, Eline et Timéo ! »
export function thanksTo(cooks: AvatarPerson[]): string {
  const names = cooks.map(firstName)
  const last = names.pop()
  return `Merci ${names.length > 0 ? `${names.join(', ')} et ${last}` : last} !`
}

// Les fanions d'une guirlande trop longue pour l'écran passent sur plusieurs.
export function garlands(text: string, longest: number): string[] {
  const lines: string[] = []
  text
    .replace(' !', '\u00a0!')
    .split(' ')
    .forEach((word) => {
      const current = lines[lines.length - 1]
      if (current !== undefined && `${current} ${word}`.length <= longest) lines[lines.length - 1] = `${current} ${word}`
      else lines.push(word)
    })
  return lines
}

function add(root: HTMLElement, className = '', drawing = ''): HTMLElement {
  const element = document.createElement('div')
  element.className = className
  element.innerHTML = drawing
  root.append(element)
  return element
}

function place(element: HTMLElement, x: number, y: number, turn = 0, scale = 1, opacity = 1, more = '') {
  element.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px) rotate(${turn.toFixed(1)}deg) scale(${max(scale, 0.001).toFixed(3)})${more}`
  element.style.opacity = String(opacity)
}

function addPerson(root: HTMLElement, person: AvatarPerson, size: number): HTMLElement {
  const element = add(root, 'bq-p')
  element.style.width = element.style.height = `${size}px`
  if (person.photoUrl) {
    const photo = document.createElement('img')
    photo.className = 'bq-av'
    photo.src = person.photoUrl
    photo.alt = ''
    photo.draggable = false
    element.append(photo)
  } else {
    const initials = add(element, `bq-av ui-av-${person.tone}`)
    initials.textContent = person.initials
    initials.style.fontSize = `${size * 0.36}px`
  }
  return element
}

export function setBanquet(root: HTMLElement, { cooks, guests }: Guests, cue: Cue, now: () => number) {
  const W = root.clientWidth || window.innerWidth
  const H = root.clientHeight || window.innerHeight
  const count = guests.length
  root.replaceChildren()

  // --- La tablée : des rangs décalés, du fond vers la table.
  const size = clamp(min(W / 11, H * 0.105), 40, 92)
  const perRow = min(count, floor((W - 20) / (size * 1.42)))
  const rows = min(3, ceil(count / perRow))
  const seats = Array.from({ length: rows }, (_, row) => floor(count / rows) + (row < count % rows ? 1 : 0))
  const gap = min(size * 2.15, (W - 16) / (seats[0] + 0.5))
  const tableY = H * 0.76
  const rowGap = size * 1.36
  const topY = tableY - size * 1.5 - (rows - 1) * rowGap

  const sun = add(root, '', rays(W, H, W / 2, tableY))
  sun.style.transformOrigin = `50% ${tableY}px`
  const syllables = ['Mer', 'ci !'].map((text, index) => {
    const element = add(root, `bq-syl${index ? ' is-second' : ''}`)
    element.textContent = text
    element.style.fontSize = `${clamp(W * 0.17, 70, 190)}px`
    return element
  })
  const syllableSize = clamp(W * 0.17, 70, 190)

  const dancerSize = clamp(W * 0.085, 44, 96)
  const dancers = Array.from({ length: 5 }, (_, index) => {
    const element = add(root, '', vegetable(index, dancerSize))
    element.style.transformOrigin = '50% 100%'
    return element
  })

  let index = 0
  const people = seats
    .map((places, row) => ({ places, row }))
    .reverse()
    .flatMap(({ places, row }) => Array.from({ length: places }, (_, seat) => ({ row, seat, places })))
    .map(({ row, seat, places }) => {
      const number = index++
      const shift = rows > 1 && places === seats[0] ? (row % 2 ? gap / 4 : -gap / 4) : 0
      const torso = add(root, '', body(BODIES[number % BODIES.length]))
      torso.style.width = `${size * 1.25}px`
      const element = addPerson(root, guests[number], size)
      const hands = [false, true].map((fork) => {
        const drawn = add(root, '', hand(fork))
        drawn.style.width = `${size * 0.27}px`
        return drawn
      })
      const person = { element, torso, hands, x: W / 2 + (seat - (places - 1) / 2) * gap + shift, y: tableY - size * 1.5 - row * rowGap, up: 0.05 + chance(number + 4) * 0.8, hop: -9 }
      element.addEventListener('click', () => (person.hop = now()))
      return person
    })
  const hats = people.map(() => {
    const element = add(root, '', TOQUE)
    element.style.width = `${size * 0.8}px`
    return element
  })

  const cloth = add(root, '', table(W, H * 0.4))
  const plates = Array.from({ length: max(1, min(perRow, floor(W / 110))) }, (_, number) => add(root, '', plate(number)))
  const lyrics = cue.lines.map(([from, to, text]) => {
    const element = add(root, 'bq-line')
    element.style.fontSize = `${clamp(W * 0.056, 21, 44)}px`
    const words = text.split(' ').map((word) => {
      const span = document.createElement('span')
      span.textContent = word
      element.append(span, ' ')
      return span
    })
    return { from, to, element, words }
  })

  // --- La guirlande, au nom des cuisiniers.
  const lines = garlands(thanksTo(cooks), max(10, floor((W - 20) / (W > 700 ? 44 : 27))))
  const flagW = min(70, (W - 20) / max(...lines.map((line) => line.length)))
  const ropeTop = H * 0.03
  const sag = min(H * 0.06, 44)
  const strings = lines.map((line, number) => {
    const y = ropeTop + number * flagW * 1.6
    const cord = add(root, '', rope(W, y, sag))
    const flags = [...line].map((letter, position) => {
      if (letter.trim() === '') return null
      const element = add(root, 'bq-flag')
      element.textContent = letter
      element.style.cssText = `width:${flagW - 4}px;height:${flagW * 1.35}px;font-size:${flagW * 0.72}px;background:${FLAGS[position % FLAGS.length]}`
      return { element, x: W / 2 + (position - (line.length - 1) / 2) * flagW }
    })
    return { cord, flags, y }
  })

  // --- Les cuisiniers, en toque, portés au-dessus des têtes.
  const cookSize = min(size * 1.35, (W - 24) / (cooks.length * 1.3))
  const heroes = cooks.map((cook, number) => {
    const element = addPerson(root, cook, cookSize)
    element.classList.add('is-cook')
    const toque = add(element, 'bq-toque', TOQUE)
    toque.style.cssText = `width:${cookSize * 1.05}px;left:${-cookSize * 0.025}px;bottom:${cookSize * 0.8}px`
    const hero = { element, start: cue.arrive + number * 0.45, x: W / 2 + (number - (cooks.length - 1) / 2) * cookSize * 1.3, hop: -9 }
    element.addEventListener('click', () => (hero.hop = now()))
    return hero
  })
  const confetti = Array.from({ length: 40 }, (_, number) => {
    const element = add(root)
    element.style.cssText = `width:${8 + chance(number) * 8}px;height:${14 + chance(number + 3) * 8}px;border-radius:3px;background:${CONFETTI[number % CONFETTI.length]}`
    return element
  })

  const period = 60 / cue.bpm
  const ride = (hero: (typeof heroes)[number], t: number) => {
    const u = clamp((t - hero.start) / 3)
    const across = u < 0.5 ? -0.12 * W + 1.04 * W * ease(u * 2) : 0.92 * W + (hero.x - 0.92 * W) * ease((u - 0.5) * 2)
    return { u, x: t < hero.start ? -cookSize * 2 : across }
  }

  return function render(t: number) {
    const singing = t < cue.end
    const beat = max(0, floor((t - cue.phase) / period))
    const since = max(0, t - cue.phase - beat * period)
    const chanting = t < cue.chantEnd
    // Le coup sur la table, et les mains qui se lèvent juste avant.
    const force = !singing ? 0 : chanting ? 1 : beat % 2 ? 0.55 : 0.25
    const hit = exp(-9 * since) * force
    const raise = singing ? sin(clamp((since - period * 0.45) / (period * 0.55)) * PI) * (chanting ? 1 : 0.5) : 0
    const sway = chanting ? 0 : sin(((t - cue.phase) / period) * PI)

    place(sun, 0, 0, sin(t * 0.5) * 5, 1.15 + hit * 0.04)
    const clothY = tableY + (1 - overshoot(t / 0.5)) * H * 0.5 + hit * 4
    place(cloth, 0, clothY)

    syllables.forEach((element, second) => {
      const age = since + ((beat - second + 2) % 2) * period
      const shown = chanting && t > cue.phase && beat >= second
      place(element, second ? W / 2 + 4 : -4, max(8, topY * 0.5 - syllableSize * 0.55), second ? 4 : -5, 1 + 0.55 * exp(-14 * age), shown ? 1 - clamp((age - period * 1.5) / 0.2) : 0)
    })

    // Les légumes dansent pendant le couplet, jusqu'à l'arrivée des cuisiniers.
    dancers.forEach((element, number) => {
      const enter = overshoot((t - cue.chantEnd - number * 0.09) / 0.4)
      const leave = clamp((t - cue.arrive - number * 0.05) / 0.35)
      const jump = abs(sin(((t - cue.phase) / period) * PI + (number % 2) * (PI / 2)))
      const x = W / 2 + (number - 2) * min(W * 0.18, 210) - dancerSize / 2
      place(element, x, topY * 0.55 - dancerSize * 0.75 - jump * dancerSize * 0.6 - leave * H * 0.6, sway * 14 * (number % 2 ? 1 : -1), enter, t > cue.chantEnd && leave < 1 ? 1 : 0, ` scaleY(${(0.88 + jump * 0.18).toFixed(3)})`)
    })

    const riding = heroes.map((hero) => ride(hero, t))
    heroes.forEach((hero, number) => {
      const { u, x } = riding[number]
      const carried = t > hero.start && u < 1
      const y = topY - cookSize * 0.92 - abs(sin(carried ? t * 8.7 : ((t - cue.phase) / period) * PI)) * size * (carried ? 0.7 : 0.18)
      const hop = t - hero.hop
      place(hero.element, x - cookSize / 2, y - (hop < HOP_S ? sin((hop / HOP_S) * PI) * 70 : 0), carried ? sin(t * 5) * 22 + (u < 0.5 ? u * 720 : 0) : sin(t * 2.4 + number) * 5, 1, t > hero.start ? 1 : 0)
    })

    people.forEach((person, number) => {
      const up = overshoot((t - person.up) / 0.35)
      const near = max(0, ...heroes.map((hero, cook) => (t > hero.start ? exp(-(((person.x - riding[cook].x) / (size * 1.6)) ** 2)) : 0)))
      const party = t > cue.shout
      const wave = party ? max(0, sin(t * 3.4 - (person.x / W) * 5)) * size * 0.22 : 0
      const hop = t - person.hop
      const hopping = hop < HOP_S
      const x = person.x + sway * size * 0.12
      const y = person.y + (1 - up) * size * 5 - hit * size * 0.13 - wave - near * size * 0.18 - (hopping ? sin((hop / HOP_S) * PI) * size * 0.8 : 0) + sin(t * 2.2 + number) * 2
      const shown = t > person.up ? 1 : 0
      place(person.element, x - size / 2, y, sway * 8 + sin(t * 4.4 + number) * 3 + (hopping ? (hop / HOP_S) * 360 : 0), 1 + hit * 0.05, shown)
      place(person.torso, person.x - size * 0.625 + sway * size * 0.05, y + size * 0.72, sway * 3, 1, shown)
      person.hands.forEach((element, side) => {
        const direction = side ? 1 : -1
        const air = max(near, party ? 0.55 + 0.45 * sin(t * 7 + number + side) : t > cue.arrive ? 0.35 : 0)
        place(element, x + direction * size * 0.56 - size * 0.135, y + size * 0.62 - raise * size * 0.5 - air * size * 0.75 + hit * size * 0.12, direction * (12 + air * 14), 1, shown)
      })
      const thrown = t - cue.shout - chance(number) * 0.25
      if (thrown < 0 || thrown > 1.5) hats[number].style.opacity = '0'
      else place(hats[number], person.x - size * 0.4 + (chance(number + 9) - 0.5) * 90 * thrown, person.y - size * 0.5 - H * 1.15 * thrown + H * 0.85 * thrown * thrown, (chance(number + 2) - 0.5) * 700 * thrown)
    })

    plates.forEach((element, number) => {
      const jump = sin(clamp(since / 0.3) * PI) * size * 0.42 * force
      place(element, (W * (number + 0.5)) / plates.length - 42, clothY - 26 - jump, sin(number * 3) * jump * 0.5)
    })

    // Le karaoké, sur la nappe : chaque mot s'allume à son tour.
    lyrics.forEach(({ from, to, element, words }, number) => {
      const until = cue.lines[number + 1]?.[0] ?? cue.shout + 3.5
      const shown = t >= from - 0.25 && t < until - 0.25
      place(element, 0, clothY + 74, 0, 0.9 + 0.1 * overshoot((t - from + 0.25) / 0.25), shown ? 1 : 0)
      words.forEach((word, position) => word.classList.toggle('is-sung', t >= from + ((to - from) * position) / words.length))
    })

    const drop = (1 - overshoot((t - cue.arrive) / 0.6)) * -H * 0.4
    strings.forEach(({ cord, flags, y }) => {
      const hung = t > cue.arrive ? 1 : 0
      place(cord, 0, drop, 0, 1, hung)
      flags.forEach((flag, position) => {
        if (!flag) return
        const hang = y + 4 * sag * (flag.x / W) * (1 - flag.x / W)
        place(flag.element, flag.x - flagW / 2 + 2, hang + drop + 2, sin(t * 2.6 + position * 0.7) * 5 + (1 - swing(t - cue.arrive - 0.2 - position * 0.05)) * 70, 1, hung)
      })
    })
    confetti.forEach((element, number) => {
      const falling = t - cue.shout - chance(number + 40) * 1.2
      if (falling < 0) element.style.opacity = '0'
      else place(element, chance(number + 70) * W + sin(falling * 3 + number) * 22, ((falling * H * (0.2 + chance(number) * 0.14)) % (H * 1.1)) - 30, falling * 220 + number * 40, 1, 1, ` scaleX(${cos(falling * 5 + number).toFixed(2)})`)
    })
  }
}
