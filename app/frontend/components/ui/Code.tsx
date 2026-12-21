import type { ReactNode } from 'react'

// Un CODE dans une phrase ou une ligne : numéro de compte, code de bon cadeau,
// référence. Chasse fixe sur un fond léger : il se distingue des montants.
export function Code({ children }: { children: ReactNode }) {
  return <code className="ui-code">{children}</code>
}
