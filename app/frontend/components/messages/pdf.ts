import type { PDFDocumentProxy } from 'pdfjs-dist'
import libraryUrl from 'pdfjs-dist/legacy/build/pdf.min.mjs?url'
import workerUrl from 'pdfjs-dist/legacy/build/pdf.worker.min.mjs?url'

// Lire un PDF dans le navigateur, sans lecteur installé : pdf.js, chargé
// seulement au premier PDF. Il est pris comme un simple fichier (`?url`) : il ne
// passe pas par le build, qui n'a pas de mémoire à perdre. Un serveur qui ne
// connaît pas les `.mjs` les donne sous un type que le navigateur refuse
// d'exécuter : on les relit alors en `blob:`.
type Library = typeof import('pdfjs-dist')
let library: Promise<Library> | null = null

async function script(url: string): Promise<string> {
  const response = await fetch(url)
  if (!response.ok) throw new Error('Lecteur de PDF introuvable')
  if (response.headers.get('Content-Type')?.includes('javascript')) return url
  return URL.createObjectURL(new Blob([await response.text()], { type: 'text/javascript' }))
}

function load(): Promise<Library> {
  library ??= (async () => {
    const [main, worker] = await Promise.all([script(libraryUrl), script(workerUrl)])
    const pdfjs = (await import(/* @vite-ignore */ main)) as Library
    pdfjs.GlobalWorkerOptions.workerSrc = worker
    return pdfjs
  })()
  library.catch(() => (library = null))
  return library
}

export async function openPdf(data: ArrayBuffer): Promise<PDFDocumentProxy> {
  return (await load()).getDocument({ data }).promise
}

export async function drawPage(pdf: PDFDocumentProxy, number: number, width: number): Promise<HTMLCanvasElement> {
  const page = await pdf.getPage(number)
  const viewport = page.getViewport({ scale: width / page.getViewport({ scale: 1 }).width })
  const canvas = document.createElement('canvas')
  canvas.width = viewport.width
  canvas.height = viewport.height
  await page.render({ canvas, viewport }).promise
  return canvas
}

export async function firstPage(data: ArrayBuffer): Promise<Blob | null> {
  const pdf = await openPdf(data)
  try {
    const canvas = await drawPage(pdf, 1, 700)
    return await new Promise((done) => canvas.toBlob(done, 'image/jpeg', 0.82))
  } finally {
    void pdf.loadingTask.destroy()
  }
}
