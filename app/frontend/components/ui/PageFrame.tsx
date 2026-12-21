import type { ReactNode } from 'react'

import { Flash } from './Flash'

// Le cadre commun de TOUS les écrans React, posé par `createInertiaApp`
// (`layout`, entrypoints/inertia.tsx) : les messages flash au-dessus de la
// page. La coquille v2 (barre latérale, ⌘K) reste rendue par Rails autour.
export function PageFrame({ children }: { children: ReactNode }) {
  return (
    <>
      <Flash />
      {children}
    </>
  )
}
