// `@rails/activestorage` ne livre pas ses types : seulement ce qu'on en utilise.
declare module '@rails/activestorage' {
  export type Blob = { signed_id: string; filename: string }

  export class DirectUpload {
    constructor(file: File, url: string)
    create(callback: (error: Error | null, blob: Blob) => void): void
  }
}
