import { DirectUpload } from '@rails/activestorage'

import type { SentFile } from './api'
import { firstPage } from './pdf'
import type { FileKind, MessageFile } from './types'

const MAX = 200e6
const IMAGES = ['image/png', 'image/jpeg', 'image/gif', 'image/webp', 'image/avif']

// Un fichier choisi, qui part tout de suite : quand on appuie sur « Envoyer »,
// il est souvent déjà arrivé. L'aperçu léger (photo réduite, première page d'un
// PDF, image d'une vidéo) se dessine ici, dans le navigateur.
export class Upload {
  readonly uid = `f${Math.random().toString(36).slice(2)}`
  readonly kind: FileKind
  readonly src: string
  progress = 0
  error: string | null = null
  preview: string | null = null
  private file: File
  private width?: number
  private height?: number
  private sending: Promise<SentFile> | null = null

  constructor(file: File, private changed: () => void) {
    this.file = file
    this.kind = kindOf(file)
    this.src = URL.createObjectURL(file)
    this.start()
  }

  get name() {
    return this.file.name || 'Image collée.png'
  }

  // Une fois envoyé, ou une nouvelle tentative si l'envoi avait échoué.
  ready(): Promise<SentFile> {
    return this.sending ?? this.start()
  }

  asFile(): MessageFile {
    return { id: this.uid, kind: this.kind, name: this.name, size: this.file.size, width: this.width ?? null, height: this.height ?? null, src: this.src, preview: this.preview }
  }

  private start(): Promise<SentFile> {
    this.error = null
    const sending = this.send()
    this.sending = sending
    sending.catch((error: Error) => {
      this.sending = null
      this.error = error.message
      this.changed()
    })
    return sending
  }

  private async send(): Promise<SentFile> {
    if (this.file.size > MAX) throw new Error(`« ${this.name} » dépasse 200 Mo.`)
    const image = await this.draw().catch(() => null)
    if (image) {
      this.preview = URL.createObjectURL(image)
      this.changed()
    }
    const [signed_id, preview_id] = await Promise.all([
      upload(this.file, (part) => {
        this.progress = part
        this.changed()
      }),
      image ? upload(new File([image], 'apercu.jpg', { type: 'image/jpeg' })) : undefined,
    ])
    this.progress = 1
    this.changed()
    return { signed_id, preview_id, name: this.name, width: this.width, height: this.height }
  }

  private async draw(): Promise<Blob | null> {
    if (this.kind === 'pdf') return firstPage(await this.file.arrayBuffer())
    if (this.kind === 'video') return this.poster()
    if (this.kind !== 'image') return null
    const image = new Image()
    image.src = this.src
    await image.decode()
    this.width = image.naturalWidth
    this.height = image.naturalHeight
    // Un GIF garde son mouvement, une petite image se montre telle quelle.
    return this.file.type === 'image/gif' || this.file.size < 250e3 ? null : shrink(image, image.naturalWidth, image.naturalHeight)
  }

  private async poster(): Promise<Blob | null> {
    const video = document.createElement('video')
    video.muted = true
    video.playsInline = true
    video.preload = 'auto'
    const seen = new Promise<void>((done, fail) => {
      video.onloadeddata = () => (video.currentTime = Math.min(0.1, video.duration || 0))
      video.onseeked = () => done()
      video.onerror = () => fail(new Error('Vidéo illisible'))
      setTimeout(() => fail(new Error('Trop long')), 8000)
    })
    video.src = `${this.src}#t=0.1`
    await seen
    this.width = video.videoWidth
    this.height = video.videoHeight
    return shrink(video, video.videoWidth, video.videoHeight)
  }
}

function kindOf(file: File): FileKind {
  if (IMAGES.includes(file.type)) return 'image'
  if (/^video\/(mp4|quicktime|webm|x-m4v)$/.test(file.type)) return 'video'
  return file.type === 'application/pdf' || /\.pdf$/i.test(file.name) ? 'pdf' : 'doc'
}

async function shrink(source: CanvasImageSource, width: number, height: number): Promise<Blob | null> {
  const scale = Math.min(1, 1000 / Math.max(width, height))
  const canvas = document.createElement('canvas')
  canvas.width = Math.round(width * scale)
  canvas.height = Math.round(height * scale)
  const pen = canvas.getContext('2d')
  if (!pen) return null
  pen.fillStyle = '#fff'
  pen.fillRect(0, 0, canvas.width, canvas.height)
  pen.drawImage(source, 0, 0, canvas.width, canvas.height)
  return new Promise((done) => canvas.toBlob(done, 'image/jpeg', 0.82))
}

function upload(file: File, progress?: (part: number) => void): Promise<string> {
  return new Promise((done, fail) => {
    new DirectUpload(file, '/rails/active_storage/direct_uploads', {
      directUploadWillStoreFileWithXHR: (xhr) => xhr.upload.addEventListener('progress', (event) => progress?.(event.loaded / event.total)),
    }).create((error, blob) => (error ? fail(new Error(`« ${file.name} » n’est pas arrivé.`)) : done(blob.signed_id)))
  })
}

// Une photo d'iPhone au format HEIC ne s'affiche que chez Apple : on l'envoie en
// JPEG quand ce navigateur sait la lire, sinon elle reste un document.
export async function readable(file: File): Promise<File> {
  if (!/^image\/hei[cf]$/.test(file.type) && !/\.hei[cf]$/i.test(file.name)) return file
  try {
    const image = new Image()
    image.src = URL.createObjectURL(file)
    await image.decode()
    const canvas = document.createElement('canvas')
    canvas.width = image.naturalWidth
    canvas.height = image.naturalHeight
    canvas.getContext('2d')?.drawImage(image, 0, 0)
    const blob = await new Promise<Blob | null>((done) => canvas.toBlob(done, 'image/jpeg', 0.9))
    return blob ? new File([blob], file.name.replace(/\.\w+$/, '.jpg'), { type: 'image/jpeg' }) : file
  } catch {
    return file
  }
}
