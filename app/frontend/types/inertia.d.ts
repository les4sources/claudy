// Données partagées par TOUS les écrans React (`InertiaShared`).
// Garder ce type aligné sur `app/controllers/concerns/inertia_shared.rb`.
import '@inertiajs/core'

import type { Shell } from '../components/shell/types'

export type CurrentUser = {
  name: string
  firstName: string
}

declare module '@inertiajs/core' {
  export interface InertiaConfig {
    sharedPageProps: {
      currentUser: CurrentUser | null
      shell: Shell | null
    }
    flashDataType: {
      notice?: string
      info?: string
      alert?: string
    }
  }
}
