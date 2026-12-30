// L'effet de saison autour de la fenêtre de messagerie (Michael, 2026-12-30 :
// « ce serait sympa pour l'hiver. On changera plus tard pour que ce soit un
// effet par saison »). Pour l'instant : l'hiver.
//
// Une saison = ce qui se pose sur le bord de la fenêtre (`cap`, un SVG) et ce
// qui tombe derrière elle (`flake` en crée un, `draw` le dessine).
type Flake = { x: number; y: number; star: boolean; r: number; v: number; sway: number; p: number }
type Season = {
  cap: (width: number) => string
  flake: (at: { x: number; y: number }) => Flake
  draw: (pen: CanvasRenderingContext2D, flake: Flake, x: number, alpha: number, now: number) => void
}

const winter: Season = {
  // La neige posée : des bosses inégales dessus, des coulées arrondies dessous,
  // et les coins de la fenêtre suivis. Toujours la même pour une même largeur.
  cap(w) {
    const r = 20
    let seed = 7
    const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
    const row = (min: number, max: number, low: number, high: number) => {
      const bumps: [center: number, size: number, height: number][] = []
      for (let x = -20; x < w + 60; ) {
        const size = min + rnd() * (max - min)
        bumps.push([x + size / 2, size, low + rnd() ** 1.6 * (high - low)])
        x += size * 0.62
      }
      return bumps
    }
    const dome = (bumps: ReturnType<typeof row>, x: number) =>
      bumps.reduce((top, [center, size, height]) => {
        const k = (x - center) / (size / 2)
        return Math.abs(k) < 1 ? Math.max(top, height * Math.sqrt(1 - k * k)) : top
      }, 0)
    const hills = row(70, 170, 5, 13)
    const drops = row(16, 46, 1, 8)
    const corner = (x: number) => {
      const d = Math.min(x, w - x)
      return d < r ? r - Math.sqrt(r * r - (r - d) ** 2) : 0
    }
    const ease = (x: number) => Math.sin((Math.min(1, Math.max(0, (Math.min(x, w - x) - 5) / 34)) * Math.PI) / 2)
    const xs: number[] = []
    for (let x = 5; x <= w - 5; x += 2) xs.push(x)
    const soft = (height: (x: number) => number, reach: number) => {
      const values = xs.map(height)
      return values.map((_, i) => {
        const near = values.slice(Math.max(0, i - reach), i + reach + 1)
        return near.reduce((sum, value) => sum + value, 0) / near.length
      })
    }
    const high = soft((x) => dome(hills, x), 7)
    const low = soft((x) => dome(drops, x), 2)
    const top = xs.map((x, i) => `${x} ${(corner(x) - ease(x) * (7 + high[i])).toFixed(1)}`)
    const under = xs.map((x, i) => `${x} ${(corner(x) + ease(x) * (1.5 + low[i])).toFixed(1)}`)
    return `<svg width="${w}" height="44" viewBox="0 -30 ${w} 44"><defs><linearGradient id="mg-snow" gradientUnits="userSpaceOnUse" x1="0" y1="-20" x2="0" y2="10"><stop offset=".3" stop-color="#fff"/><stop offset=".72" stop-color="#f1f7fa"/><stop offset="1" stop-color="#c4d8e2"/></linearGradient></defs><path d="M${top.join('L')}L${under.reverse().join('L')}Z" fill="url(#mg-snow)"/><path d="M${top.join('L')}" fill="none" stroke="#bfd2dc" stroke-width="1"/></svg>`
  },
  // Un flocon sur trois a ses six branches ; les autres sont de simples points doux.
  flake(at) {
    const star = Math.random() < 0.36
    return { ...at, star, r: star ? 4 + Math.random() * 3.5 : 1.2 + Math.random() * 1.6, v: 13 + Math.random() * 18, sway: 5 + Math.random() * 11, p: Math.random() * 7 }
  },
  draw(pen, flake, x, alpha, now) {
    pen.save()
    pen.globalAlpha = alpha
    pen.translate(x, flake.y)
    pen.strokeStyle = pen.fillStyle = '#9dbac9'
    pen.lineWidth = 1.1
    pen.lineCap = 'round'
    pen.beginPath()
    if (flake.star) {
      pen.rotate(flake.p + now / 5200)
      for (let i = 0; i < 6; i++) {
        pen.rotate(Math.PI / 3)
        pen.moveTo(0, 0)
        pen.lineTo(0, flake.r)
        pen.moveTo(-flake.r * 0.26, flake.r * 0.88)
        pen.lineTo(0, flake.r * 0.6)
        pen.lineTo(flake.r * 0.26, flake.r * 0.88)
      }
      pen.stroke()
    } else {
      pen.globalAlpha = alpha * 0.75
      pen.arc(0, 0, flake.r, 0, 7)
      pen.fill()
    }
    pen.restore()
  },
}

// L'hiver, du 1er décembre au 20 mars. Les autres saisons attendent leur effet.
export function seasonOf(date: Date): Season | null {
  const day = (date.getMonth() + 1) * 100 + date.getDate()
  return day >= 1201 || day <= 320 ? winter : null
}

// Pose l'effet autour de la fenêtre et le fait vivre ; rend de quoi le ranger.
// `wide` : la grande fenêtre, les flocons tombent sur tout l'écran flouté. Sinon
// ils naissent en douceur juste au-dessus d'elle.
export function decorate(season: Season, win: HTMLElement, sky: HTMLCanvasElement, cap: HTMLElement, wide: boolean, fresh: boolean): () => void {
  const area = win.parentElement!
  const { offsetLeft: left, offsetTop: top, offsetWidth: width } = win
  cap.style.left = `${left}px`
  cap.style.top = `${top - 30}px`
  cap.innerHTML = season.cap(width)
  cap.classList.toggle('mg-in', fresh)

  const up = Math.min(top, 190)
  const box = wide ? { w: area.clientWidth, h: area.clientHeight } : { w: width + 40, h: Math.max(1, up - 4) }
  const density = Math.min(2, window.devicePixelRatio || 1)
  Object.assign(sky.style, { left: wide ? '0' : `${left - 20}px`, top: wide ? '0' : `${top - up}px`, width: `${box.w}px`, height: `${box.h}px` })
  sky.width = box.w * density
  sky.height = box.h * density
  const pen = sky.getContext('2d')
  const still = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches
  if (!pen || still) return () => {}

  pen.setTransform(density, 0, 0, density, 0, 0)
  const flakes = Array.from({ length: wide ? Math.round(box.w / 18) : 22 }, () => season.flake({ x: Math.random() * box.w, y: Math.random() * box.h }))
  let frame = 0
  let last = performance.now()
  const tick = (now: number) => {
    const elapsed = Math.min(0.05, (now - last) / 1000)
    last = now
    pen.clearRect(0, 0, box.w, box.h)
    for (const flake of flakes) {
      flake.y += flake.v * elapsed
      const x = flake.x + Math.sin(now / 1600 + flake.p) * flake.sway
      if (flake.y > box.h + 5) {
        flake.y = -5
        flake.x = Math.random() * box.w
      }
      const alpha = wide ? 1 : Math.min(1, Math.max(0, flake.y / 70), Math.max(0, Math.min(x, box.w - x) / 40))
      season.draw(pen, flake, x, alpha, now)
    }
    frame = requestAnimationFrame(tick)
  }
  // `requestAnimationFrame` s'arrête de lui-même quand l'onglet est caché.
  frame = requestAnimationFrame(tick)
  return () => cancelAnimationFrame(frame)
}
