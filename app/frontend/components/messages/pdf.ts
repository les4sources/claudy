import type { PDFDocumentProxy } from 'pdfjs-dist'
import libraryUrl from 'pdfjs-dist/legacy/build/pdf.min.mjs?url'
import workerUrl from 'pdfjs-dist/legacy/build/pdf.worker.min.mjs?url'

// Lire un PDF dans le navigateur, sans lecteur installé : pdf.js, chargé
// seulement au premier PDF. Il est pris comme un simple fichier (`?url`) : il ne
// passe pas par le build, qui n'a pas de mémoire à perdre.
type Library = typeof import('pdfjs-dist')
let library: Promise<Library> | null = null

function load(): Promise<Library> {
  library ??= (async () => {
    const pdfjs = (await import(/* @vite-ignore */ libraryUrl)) as Library
    pdfjs.GlobalWorkerOptions.workerSrc = workerUrl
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
