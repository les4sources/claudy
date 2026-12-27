import { Badge, Button, Card, Facts, Notice, type BadgeTone } from '../ui'
import { DocumentViewer } from './DocumentViewer'

type Trust = { tone: BadgeTone; label: string; title: string }

export type Attachment = { id: number; filename: string } & (
  | { sourceOnly: true }
  | {
      sourceOnly: false
      kind: string
      kindTrust: Trust | null
      prepaid: boolean
      fileUrl: string
      viewer: 'pdf' | 'image' | null
      facts: { label: string; value: string | null; note: string | null; trust: Trust | null }[] | null
      problem: string | null
      action: { kind: 'done' | 'existing' | 'sales' | 'create'; label: string; url: string | null }
    }
)

// Une pièce d'un mail et ce qu'on en propose, le document sous les valeurs. Le
// XML qui embarque son PDF n'est qu'une source : une ligne suffit.
export function MailAttachment({ attachment }: { attachment: Attachment }) {
  if (attachment.sourceOnly) {
    return (
      <Notice tone="ok">
        Facture électronique (UBL) lue : <strong>{attachment.filename}</strong>. Les valeurs de la pièce ci-dessous en viennent, exactes.
      </Notice>
    )
  }
  const { action } = attachment
  return (
    <Card
      title={attachment.filename}
      sub={
        <>
          {attachment.kind} <TrustBadge trust={attachment.kindTrust} />
        </>
      }
    >
      <div className="ui-stack">
        <div className="ui-bk-gestures ui-bk-start">
          {action.url ? (
            <Button href={action.url} variant={action.kind === 'create' ? 'primary' : 'secondary'}>
              {action.label}
            </Button>
          ) : (
            <span className="ui-hint">{action.label}</span>
          )}
          <Button variant="ghost" href={attachment.fileUrl} external>
            Ouvrir la pièce
          </Button>
        </div>
        {attachment.prepaid && <Notice tone="ok">Déjà payée selon la facture électronique : il ne reste rien à payer.</Notice>}
        {attachment.problem && <Notice tone="todo">{attachment.problem}</Notice>}
        {attachment.facts && (
          <Facts
            missing="Pas trouvé"
            items={attachment.facts.map((fact) => ({
              label: fact.label,
              value: fact.value && (
                <>
                  {fact.value} <TrustBadge trust={fact.trust} />
                  {fact.note && <small className="ui-xp-sub">{fact.note}</small>}
                </>
              ),
            }))}
          />
        )}
        {attachment.viewer && <DocumentViewer url={attachment.fileUrl} viewer={attachment.viewer} name={attachment.filename} />}
      </div>
    </Card>
  )
}

function TrustBadge({ trust }: { trust: Trust | null }) {
  if (!trust) return null
  return (
    <span title={trust.title}>
      <Badge tone={trust.tone}>{trust.label}</Badge>
    </span>
  )
}
