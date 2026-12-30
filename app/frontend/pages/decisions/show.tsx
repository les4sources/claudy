// Une décision : ce qui a été tranché, quand, par qui consignée, et ce qu'on en
// dit après coup. Rendu par `DecisionsController#show` (`Decisions::PageProps`).
import { Head } from '@inertiajs/react'

import { CommentThread, type ThreadProps } from '../../components/comments/CommentThread'
import type { Decision } from '../../components/decisions/types'
import { ActionButton, Button, Card, Facts, PageHeader, RichTextView } from '../../components/ui'

export type Props = {
  decision: Decision & { bodyHtml: string | null; agendaItem: string | null }
  thread: ThreadProps
  urls: { cycles: string; index: string; edit: string; show: string }
}

export default function Show({ decision, thread, urls }: Props) {
  return (
    <>
      <Head title={decision.title} />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.cycles }, { label: 'Registre des décisions', href: urls.index }, { label: decision.title }]}
        title={decision.title}
        phrase={decision.summary}
        actions={
          <>
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.show}
              method="delete"
              confirm={{ title: `Supprimer « ${decision.title} » ?`, text: 'La décision quitte le registre.', confirmLabel: 'Supprimer la décision', danger: true }}
            >
              Supprimer
            </ActionButton>
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
          </>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          {decision.bodyHtml && (
            <Card title="Le détail">
              <RichTextView html={decision.bodyHtml} />
            </Card>
          )}
          <CommentThread thread={thread} title="Discussion sur la décision" />
        </div>
        <aside className="ui-stack" aria-label="D’où vient la décision">
          <Card title="D’où elle vient">
            <Facts
              items={[
                { label: 'Prise le', value: decision.takenAt },
                { label: 'Consignée par', value: decision.recordedBy?.name },
                ...(decision.gathering ? [{ label: 'Pendant', value: <a href={decision.gathering.url}>{decision.gathering.name}</a> }] : []),
                ...(decision.project ? [{ label: 'Projet', value: <a href={decision.project.url}>{decision.project.name}</a> }] : []),
                ...(decision.agendaItem ? [{ label: 'Point d’ordre du jour', value: decision.agendaItem }] : []),
              ]}
            />
          </Card>
        </aside>
      </div>
    </>
  )
}
