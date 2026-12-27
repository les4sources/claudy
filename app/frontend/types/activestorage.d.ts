// `@rails/activestorage` ne livre pas ses types : seulement ce qu'on en utilise.
declare module '@rails/activestorage' {
  export type Blob = { signed_id: string; filename: string }

  export function start(): void

  export class DirectUpload {
    // Le délégué reçoit la requête d'envoi : de quoi suivre la progression.
    constructor(file: File, url: string, delegate?: { directUploadWillStoreFileWithXHR(xhr: XMLHttpRequest): void })
    create(callback: (error: Error | null, blob: Blob) => void): void
  }
}
