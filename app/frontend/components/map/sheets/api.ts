// Les fiches parlent à Rails en JSON, dans un format à elles (`MapSheetResponse`) :
// le même objet en `application/json` rend son GeoJSON, que lit le moteur.
import { DirectUpload } from '@rails/activestorage'

const SHEET = 'application/vnd.claudy.sheet+json'
const LOST = 'La connexion a coupé : rien n’a été enregistré. Réessaie.'

export type Method = 'get' | 'post' | 'patch' | 'delete'

export async function request<T>(url: string, method: Method = 'get', data?: object | FormData): Promise<{ ok: boolean; body: T }> {
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  const multipart = data instanceof FormData
  const response = await fetch(url, {
    method: method.toUpperCase(),
    credentials: 'same-origin',
    headers: {
      Accept: SHEET,
      ...(method !== 'get' && token && { 'X-CSRF-Token': token }),
      ...(data && !multipart && { 'Content-Type': 'application/json' }),
    },
    body: multipart ? data : data && JSON.stringify(data),
  })
  if (response.status === 401) throw new Error('Ta session a expiré. Recharge la page pour te reconnecter.')
  if (!response.headers.get('content-type')?.includes('json')) {
    if (response.status === 403) throw new Error('Tu n’as pas accès à ce geste.')
    if (response.status === 404) throw new Error('Cet objet n’est plus sur la carte.')
    throw new Error('Claudy n’a pas pu répondre. Réessaie dans un instant.')
  }
  return { ok: response.ok, body: (await response.json()) as T }
}

// Une coupure (`TypeError` du navigateur) se dit autrement qu'un refus.
export const explain = (error: unknown) => (error instanceof TypeError ? LOST : (error as Error).message)

// `speciesName` → `species_name`, comme Rails lit ses paramètres.
export function railsKeys(values: Record<string, unknown>) {
  return Object.fromEntries(Object.entries(values).map(([key, value]) => [key.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`), value]))
}

// Un fichier déjà monté n'est pas renvoyé quand Rails a refusé le formulaire.
const uploaded = new WeakMap<File, string>()

// Envoie les photos l'une après l'autre ; `onProgress` de 0 à 100, pour l'ensemble.
export async function uploadPhotos(files: File[], url: string, onProgress: (percent: number) => void): Promise<string[]> {
  const total = files.reduce((sum, file) => sum + file.size, 0) || 1
  let before = 0
  const ids: string[] = []
  for (const file of files) {
    const id = uploaded.get(file) ?? (await upload(file, url, (loaded) => onProgress(Math.min(100, Math.round(((before + loaded) / total) * 100)))))
    uploaded.set(file, id)
    ids.push(id)
    before += file.size
    onProgress(Math.min(100, Math.round((before / total) * 100)))
  }
  return ids
}

function upload(file: File, url: string, onLoaded: (bytes: number) => void): Promise<string> {
  return new Promise((resolve, reject) => {
    const watch = {
      directUploadWillStoreFileWithXHR: (xhr: XMLHttpRequest) => xhr.upload.addEventListener('progress', (event) => onLoaded(event.loaded)),
    }
    new DirectUpload(file, url, watch).create((error, blob) => {
      if (error) reject(new Error(`« ${file.name} » n’est pas parti. Vérifie la connexion et réessaie.`))
      else resolve(blob.signed_id)
    })
  })
}
