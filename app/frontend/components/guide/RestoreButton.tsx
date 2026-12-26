import { ActionButton, type ButtonVariant } from '../ui'
import type { Version } from './types'

export function RestoreButton({ version, variant }: { version: Version; variant?: ButtonVariant }) {
  return (
    <ActionButton
      small
      variant={variant}
      icon="undo"
      href={version.restoreUrl}
      method="post"
      confirm={{ title: `Revenir à la version ${version.number} ?`, text: 'Le chapitre reprend son titre et son texte d’alors. La version actuelle reste dans l’historique.', confirmLabel: 'Revenir à cette version' }}
    >
      Revenir à cette version
    </ActionButton>
  )
}
