// Le rail de droite : la fiche du rassemblement, puis ce qui en sort (les
// actions et les décisions), visibles quel que soit l'onglet ouvert.
import { router } from '@inertiajs/react'
import { useState } from 'react'

import { submitNativeForm } from '../../utils/native_form'
import { ActionButton, AvatarStack, Button, Card, Confirm, Empty } from '../ui'
import { CheckButton } from './AgendaPoint'
import { ActionForm, DecisionForm } from './forms'
import type { PageProps } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

export function Rail({ props }: { props: PageProps }) {
  const { gathering, options, actions, decisions, actionPeople, urls } = props
  const [deciding, setDeciding] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const openActions = actions.filter((action) => !action.done).length

  return (
    <aside className="gm-rail" aria-label="Le rassemblement">
      <Card title="Le rassemblement">
        <dl className="gm-facts">
          <dt>Quand</dt>
          <dd>
            {gathering.dayLine}
            <br />
            {gathering.timeLine}
          </dd>
          <dt>Où</dt>
          <dd>
            {gathering.location ?? (
              <a className="gm-link" href={urls.edit}>
                Ajouter un lieu
              </a>
            )}
          </dd>
          <dt>Pôles</dt>
          <dd>{gathering.teams.length > 0 ? gathering.teams.join(', ') : 'Aucun : tout le collectif'}</dd>
          {gathering.category && (
            <>
              <dt>Type</dt>
              <dd>
                {urls.category ? (
                  <a className="gm-link" href={urls.category}>
                    {gathering.category}
                  </a>
                ) : (
                  gathering.category
                )}
              </dd>
            </>
          )}
        </dl>
        {gathering.nextOfCategory && (
          <p className="gm-small">
            Le suivant :{' '}
            <a className="gm-link" href={gathering.nextOfCategory.url}>
              {gathering.nextOfCategory.title}
            </a>
          </p>
        )}
      </Card>

      {options.actions && (
        <Card title="Actions décidées" waiting={openActions}>
          {actions.length === 0 ? (
            <Empty>Aucune action pour l’instant.</Empty>
          ) : (
            <ul className="gm-actions">
              {actions.map((action) => (
                <li key={action.id} className={action.done ? 'is-done' : undefined}>
                  <CheckButton
                    done={action.done}
                    onToggle={() => router.patch(action.urls.toggle, {}, keep)}
                    label={action.done ? `Marquer « ${action.label} » à faire` : `Marquer « ${action.label} » comme réalisée`}
                  />
                  <div className="gm-action-m">
                    <span className="gm-action-t">{action.label}</span>
                    {action.assignees.length > 0 && (
                      <span className="gm-action-who">
                        <AvatarStack people={action.assignees} small />
                        {action.assignees.map((person) => person.name).join(', ')}
                      </span>
                    )}
                  </div>
                  <ActionButton
                    href={action.urls.update}
                    method="delete"
                    icon="x"
                    iconOnly
                    small
                    confirm={{ title: 'Supprimer cette action ?', text: action.label, confirmLabel: 'Supprimer', danger: true }}
                  >
                    {`Supprimer « ${action.label} »`}
                  </ActionButton>
                </li>
              ))}
            </ul>
          )}
          <details className="gm-rail-add">
            <summary>+ Nouvelle action</summary>
            <ActionForm url={urls.createAction} people={actionPeople} compact />
          </details>
        </Card>
      )}

      {options.decisions && (
        <Card title="Décisions prises" badge={decisions.length || undefined}>
          {deciding && (
            <DecisionForm
              url={urls.createDecision}
              gatheringId={gathering.id}
              agendaItemId={null}
              fullFormUrl={urls.newDecision}
              onDone={() => setDeciding(false)}
            />
          )}
          {decisions.length === 0 && !deciding && <Empty>Aucune décision consignée.</Empty>}
          {decisions.map((decision) => (
            <a key={decision.id} className="gm-decision" href={decision.url}>
              <span className="gm-decision-t">{decision.title}</span>
              <span className="gm-decision-s">{decision.summary}</span>
              <span className="gm-small">
                {decision.agendaItemTitle ? `${decision.agendaItemTitle} · ` : ''}
                {decision.takenAt} · par {decision.recordedBy}
              </span>
            </a>
          ))}
          {!deciding && (
            <Button small onClick={() => setDeciding(true)}>
              Consigner une décision
            </Button>
          )}
        </Card>
      )}

      <button type="button" className="gm-delete" onClick={() => setDeleting(true)}>
        Supprimer le rassemblement
      </button>
      <Confirm
        open={deleting}
        title="Supprimer ce rassemblement ?"
        confirmLabel="Supprimer"
        danger
        onConfirm={() => submitNativeForm(urls.destroy, 'delete')}
        onCancel={() => setDeleting(false)}
      >
        {gathering.title}
      </Confirm>
    </aside>
  )
}
