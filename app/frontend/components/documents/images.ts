// Une image ajoutée à un document : réduite ici (le serveur ne sait pas le
// faire), puis envoyée à Claudy, qui rend l'adresse à citer dans le texte.
const LONGEST = 1800
const HEAVY = 1_500_000

export async function addImage(image: File, url: string): Promise<string> {
  const ready = await shrink(image)
  const body = new FormData()
  body.append('image', ready, ready.type === 'image/jpeg' ? image.name.replace(/\.[^.]+$/, '') + '.jpg' : image.name)
  const response = await fetch(url, {
    method: 'POST',
    headers: { Accept: 'application/json', 'X-CSRF-Token': document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? '' },
    body,
  })
  const answer = (await response.json().catch(() => ({}))) as { url?: string; error?: string }
  if (!response.ok || !answer.url) throw new Error(answer.error)
  return answer.url
}

// La taille affichée d'une image, son plus grand côté borné.
export function fit(width: number, height: number, longest = LONGEST) {
  const ratio = Math.min(1, longest / Math.max(width, height))
  return { width: Math.max(1, Math.round(width * ratio)), height: Math.max(1, Math.round(height * ratio)) }
}

// Redessinée, une photo est droite, légère, et sans le lieu où elle a été prise.
// Un GIF part tel quel : il s'arrêterait de bouger.
async function shrink(image: File): Promise<Blob> {
  if (image.type === 'image/gif') return image

  const source = await read(image)
  const { width, height } = fit(source.naturalWidth, source.naturalHeight)
  const canvas = document.createElement('canvas')
  canvas.width = width
  canvas.height = height
  const context = canvas.getContext('2d', { alpha: false })!
  context.fillStyle = '#fff'
  context.fillRect(0, 0, width, height)
  context.drawImage(source, 0, 0, width, height)
  // Une capture d'écran ou un dessin reste net en PNG, sauf s'il pèse trop.
  if (image.type === 'image/png' || image.type === 'image/svg+xml') {
    const sharp = await write(canvas, 'image/png')
    if (sharp.size <= HEAVY) return sharp
  }
  return write(canvas, 'image/jpeg')
}

function read(image: File): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const address = URL.createObjectURL(image)
    const element = new Image()
    element.onload = () => {
      URL.revokeObjectURL(address)
      resolve(element)
    }
    element.onerror = () => {
      URL.revokeObjectURL(address)
      reject(new Error('Ton navigateur ne sait pas lire cette image. Essaie en JPEG ou en PNG.'))
    }
    element.src = address
  })
}

function write(canvas: HTMLCanvasElement, type: string): Promise<Blob> {
  return new Promise((resolve, reject) => canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error())), type, 0.85))
}
