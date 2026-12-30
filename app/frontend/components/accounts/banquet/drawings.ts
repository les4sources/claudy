// Les dessins du banquet, en SVG : des textes figés, jamais une donnée.
const VEGETABLES = [
'<path d="M20 58C10 40 8 24 12 18q8-6 16 0c4 6 2 22-8 40Z" fill="#f08a24"/><path d="M20 58C27 40 28 26 25 16l3 2c4 6 2 22-8 40Z" fill="#c9650f"/><path d="M13 30h7M15 40h6" stroke="#c9650f" stroke-width="2" stroke-linecap="round"/><path d="M20 18C12 12 11 6 13 2c5 3 6 7 7 12 0-6 3-11 8-12 1 7-3 12-8 16Z" fill="#3fa35b"/>',
'<circle cx="20" cy="34" r="19" fill="#d9402b"/><path d="M33 20a19 19 0 0 1-22 31 19 19 0 0 0 22-31Z" fill="#ad2a1b"/><ellipse cx="13" cy="28" rx="4" ry="6" fill="#f0836f" transform="rotate(25 13 28)"/><path d="m20 20-10-3 7-2 3-7 3 7 8 1-7 4-2 6Z" fill="#2f8a4b"/>',
'<path d="M14 30h12l3 22q-9 7-18 0Z" fill="#f3e6d0"/><path d="M21 30h5l3 22q-3 3-7 3Z" fill="#d8c3a2"/><path d="M1 32C1 14 11 8 20 8s19 6 19 24q-19 6-38 0Z" fill="#a8643c"/><path d="M28 10c7 4 11 10 11 22q-5 2-10 2 4-14-1-24Z" fill="#84482a"/><circle cx="13" cy="20" r="3" fill="#e2b48f"/>',
'<path d="M20 18C6 26 3 58 18 58s20-30 6-42Z" fill="#6d3b78"/><path d="M27 20c8 14 3 38-9 38 13 0 18-28 6-42Z" fill="#4c2556"/><path d="M11 32q-3 8-1 15" stroke="#a974b3" stroke-width="3" fill="none" stroke-linecap="round"/><path d="M12 22q8-9 18-3l-3-7 3-8-6 1-2 6q-8 2-10 11Z" fill="#2f8a4b"/>',
'<path d="M16 24h8l1 30q-5 6-10 0Z" fill="#f6f3e2"/><path d="M16 26C6 18 6 8 4 2l10 8 6-9 6 9 10-8c-2 8-2 16-12 24Z" fill="#3fa35b"/><path d="M20 26 14 8M20 26l7-17" stroke="#256e3b" stroke-width="2"/>',
]

export const vegetable = (index: number, width: number) =>
  `<svg width="${width}" height="${width * 1.5}" viewBox="0 0 40 60">${VEGETABLES[index % VEGETABLES.length]}</svg>`

export const TOQUE =
  '<svg viewBox="0 0 80 66" width="100%"><path d="M16 40C-6 38 0 8 24 14 32-4 58-2 60 14c22-4 26 24 4 27v18H16Z" fill="#fff"/><path d="M60 14c22-4 26 24 4 27v18H52V41q12-9 8-27Z" fill="#dfe6e4"/><rect x="14" y="50" width="52" height="14" rx="4" fill="#e9eeec"/><path d="M30 32v14M42 34v12" stroke="#cfd8d6" stroke-width="3" stroke-linecap="round"/></svg>'

const FORK = '<path d="M12 70V26M5 4v14q0 8 7 8t7-8V4M12 4v18" stroke="#fff" stroke-width="4.5" fill="none" stroke-linecap="round"/>'
const KNIFE = '<path d="M12 70V34M12 36V4q9 6 7 32Z" stroke="#fff" fill="#fff" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/>'
export const hand = (fork: boolean) =>
  `<svg viewBox="0 0 24 70" width="100%">${fork ? FORK : KNIFE}<circle cx="12" cy="54" r="11" fill="#224246"/></svg>`

export const body = (color: string) =>
  `<svg viewBox="0 0 100 100" width="100%"><path d="M8 100V48Q8 8 50 8t42 40v52Z" fill="${color}"/><path d="M66 11q26 8 26 37v52H72V50Q72 24 66 11Z" fill="rgba(24,47,50,.18)"/></svg>`

export const plate = (index: number) =>
  `<svg width="84" height="50" viewBox="0 0 84 50"><g transform="translate(26 -14) rotate(18 20 30) scale(.75)">${VEGETABLES[index % VEGETABLES.length]}</g><path d="M0 28h84q-6 18-28 20H28Q6 46 0 28Z" fill="#fff"/><path d="M56 28h28q-6 18-28 20H44q12-6 12-20Z" fill="#cfdcdb"/><path d="M4 34h74" stroke="#224246" stroke-width="3"/></svg>`

export const rays = (width: number, height: number, x: number, y: number) => {
  const reach = width + height
  const point = (angle: number) => `${x + Math.cos(angle) * reach} ${y + Math.sin(angle) * reach}`
  const paths = Array.from({ length: 9 }, (_, index) => {
    const from = Math.PI + (index * Math.PI) / 9 + 0.05
    return `<path d="M${x} ${y}L${point(from)}L${point(from + Math.PI / 18)}Z" fill="#f3d23c"/>`
  })
  return `<svg width="${width}" height="${height}">${paths.join('')}</svg>`
}

export const table = (width: number, height: number) => {
  const scallops = Array.from({ length: Math.ceil(width / 60) }, () => 'a30 24 0 0 1-60 0').join('')
  return `<svg width="${width}" height="${height}"><rect y="18" width="${width}" height="${height}" fill="#e8603c"/><path d="M0 0H${width}V40${scallops}V0Z" fill="#faf6f0"/><path d="M0 14H${width}" stroke="#e7dfd2" stroke-width="3"/></svg>`
}

export const rope = (width: number, top: number, sag: number) =>
  `<svg width="${width}" height="60"><path d="M0 ${top}Q${width / 2} ${top + sag * 2} ${width} ${top}" stroke="#182f32" stroke-width="4" fill="none"/></svg>`
