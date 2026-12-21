// Données partagées par TOUS les écrans React (`InertiaController#inertia_share`).
// Garder ce type aligné sur `app/controllers/inertia_controller.rb`.
import '@inertiajs/core'

export type CurrentUser = {
  name: string
  firstName: string
}

declare module '@inertiajs/core' {
  export interface InertiaConfig {
    sharedPageProps: {
      currentUser: CurrentUser | null
    }
    flashDataType: {
      notice?: string
      info?: string
      alert?: string
    }
  }
}
