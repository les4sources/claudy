import { Button, Dialog, Notice, Skeleton } from '../../ui'
import { EntryDetails, type Entry } from '../EntryDetails'
import type { LedgerLine } from './types'
import { useOnDemand } from './useOnDemand'

// L'écriture d'une ligne, lue sans quitter le grand livre. `entryId` : celle
// qu'on lit, la sienne ou celle qui la contre-passe.
export function EntryDialog({
  line,
  entryId,
  entry,
  onOpen,
  onChange,
  onClose,
}: {
  line: Pick<LedgerLine, 'id' | 'entryId' | 'reference' | 'label' | 'dateLabel' | 'url'>
  entryId: number
  entry?: Entry | null
  onOpen: (entryId: number) => void
  // Changer le compte de la ligne d'où l'on vient.
  onChange?: () => void
  onClose: () => void
}) {
  const state = useOnDemand('entry', 'ecriture', entryId)
  const shown = state === 'ready' && entry?.id === entryId ? entry : null
  const own = entryId === line.entryId

  return (
    <Dialog
      open
      wide
      dirty={false}
      title={shown?.reference ?? (own ? line.reference : 'L’écriture')}
      over={shown ? `${shown.label} · ${shown.dateLabel}` : own ? `${line.label} · ${line.dateLabel}` : undefined}
      onClose={onClose}
      footer={
        <>
          {own && onChange && (
            <Button small variant="primary" onClick={onChange}>
              Changer le compte de la ligne
            </Button>
          )}
          <Button small variant="ghost" href={shown?.url ?? line.url}>
            Ouvrir la page
          </Button>
        </>
      }
    >
      <div className="ui-stack">
        {shown ? (
          <EntryDetails entry={shown} highlight={own ? line.id : undefined} onOpen={onOpen} />
        ) : state === 'loading' ? (
          <Skeleton />
        ) : (
          <Notice tone="no">L’écriture n’a pas pu se charger. Ferme et réessaie.</Notice>
        )}
      </div>
    </Dialog>
  )
}
