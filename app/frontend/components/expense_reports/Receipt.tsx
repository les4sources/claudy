import { Code, Status } from '../ui'

export type ReceiptProps = { label: string; url?: string; number?: string | null; missing?: boolean } | null

// Où est la pièce d'une dépense : déposée, sur papier (et son numéro), ou
// manquante. Un trajet n'en a pas.
export function Receipt({ receipt }: { receipt: ReceiptProps }) {
  if (!receipt) return <>—</>
  if (receipt.url) {
    return (
      <a className="ui-card-link" href={receipt.url} target="_blank" rel="noopener">
        {receipt.label}
      </a>
    )
  }
  if (receipt.missing) return <Status kind="todo" label={receipt.label} />
  return (
    <>
      {receipt.label} {receipt.number && <Code>{receipt.number}</Code>}
    </>
  )
}
