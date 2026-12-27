// Le tableau de bord d'un MEMBRE (issue #323) : ce qui attend sa réponse, ses
// prochains services, ce qu'il porte dans le collectif. Les comptes sont
// partagés : une liste choisit qui on regarde. AUCUN MONTANT.
// Rendu par `PagesController#dashboard` (`Dashboards::PageProps`).
import { Head, router } from '@inertiajs/react'

import { CycleCard, GatheringCard, RolesCard, type CollectiveWork } from '../../components/dashboard/Collective'
import { Pending, Unconfirmed, Upcoming, type KitchenWork } from '../../components/dashboard/Kitchen'
import type { StatusOf } from '../../components/stays/types'
import { ActionButton, Button, Card, Empty, PageHeader, Row, Rows, SearchableSelect, Status, StayModal, type SelectOption } from '../../components/ui'

export type Props = {
  human: { id: number; name: string } | null
  members: SelectOption[]
  notifications: { unread: number; latest: { id: number; title: string; body: string | null; read: boolean; at: string; url: string }[] }
  urls: { newExpenseReport: string | null; newMileageReport: string | null; notifications: string; readAll: string }
  // Absents tant qu'aucun membre n'est choisi.
  kitchen?: KitchenWork
  collective?: CollectiveWork | null
  tasks?: { id: number; title: string; url: string; detail: string | null; due: string | null; late: boolean }[]
  expenseReports?: { openCount: number; url: string; reports: { id: number; title: string; url: string; detail: string; status: StatusOf }[] } | null
}

export default function Dashboard({ human, members, notifications, urls, kitchen, collective, tasks, expenseReports }: Props) {
  const title = human ? `Tableau de bord de ${human.name}` : 'Tableau de bord'
  return (
    <StayModal>
      <Head title={title} />
      <PageHeader
        title={title}
        phrase={human ? undefined : 'Choisis un membre pour voir ses services, ses actions et ses rôles.'}
        actions={
          <>
            <div className="ui-dash-who">
              <SearchableSelect
                label="Membre"
                hideLabel
                options={members}
                value={human ? String(human.id) : ''}
                placeholder="Choisis un membre"
                onChange={(id) => id && router.get(window.location.pathname, { human_id: id })}
              />
            </div>
            {urls.newExpenseReport && (
              <Button icon="receipt" href={urls.newExpenseReport}>
                Note de frais
              </Button>
            )}
            {urls.newMileageReport && (
              <Button icon="van" href={urls.newMileageReport}>
                Note de mission
              </Button>
            )}
          </>
        }
      />
      <div className="ui-split">
        <div className="ui-stack">
          {kitchen && (
            <>
              <Pending kitchen={kitchen} />
              <Upcoming kitchen={kitchen} />
              <Unconfirmed kitchen={kitchen} />
            </>
          )}
          {collective && (
            <>
              <CycleCard work={collective} />
              <GatheringCard work={collective} />
            </>
          )}
          {!human && <Notifications notifications={notifications} urls={urls} />}
        </div>
        <div className="ui-stack">
          {human && <Notifications notifications={notifications} urls={urls} />}
          {collective && <RolesCard work={collective} />}
          {tasks && (
            <Card title="Mes tâches">
              {tasks.length === 0 ? (
                <Empty>Aucune tâche à faire.</Empty>
              ) : (
                <Rows>
                  {tasks.map((task) => (
                    <Row
                      key={task.id}
                      icon="folder"
                      title={task.title}
                      href={task.url}
                      sub={[task.detail, task.late ? null : task.due]}
                      status={task.late && task.due && <Status kind="no" label={task.due} />}
                    />
                  ))}
                </Rows>
              )}
            </Card>
          )}
          {expenseReports && (
            <Card title="Mes notes de frais" sub={expenseReports.openCount > 0 ? `${expenseReports.openCount} en cours` : undefined}>
              {expenseReports.reports.length === 0 ? (
                <Empty>Aucune note de frais pour l’instant.</Empty>
              ) : (
                <Rows>
                  {expenseReports.reports.map((report) => (
                    <Row key={report.id} icon="receipt" title={report.title} href={report.url} sub={[report.detail]} status={<Status {...report.status} />} />
                  ))}
                </Rows>
              )}
              <a className="ui-card-link ui-card-foot" href={expenseReports.url}>
                Toutes mes notes de frais
              </a>
            </Card>
          )}
        </div>
      </div>
    </StayModal>
  )
}

// Celles du compte connecté, jamais du membre regardé.
function Notifications({ notifications, urls }: Pick<Props, 'notifications' | 'urls'>) {
  const { unread, latest } = notifications
  return (
    <Card title="Notifications" badge={unread > 0 ? `${unread} non lue${unread > 1 ? 's' : ''}` : undefined}>
      {latest.length === 0 ? (
        <Empty>Aucune notification.</Empty>
      ) : (
        <Rows>
          {latest.map((notification) => (
            <Row
              key={notification.id}
              icon="bell"
              title={notification.title}
              href={notification.url}
              sub={[notification.body, notification.at]}
              status={!notification.read && <Status kind="todo" label="Non lue" />}
            />
          ))}
        </Rows>
      )}
      {unread > 0 && (
        <ActionButton small href={urls.readAll}>
          Tout marquer comme lu
        </ActionButton>
      )}
      <a className="ui-card-link ui-card-foot" href={urls.notifications}>
        Toutes les notifications
      </a>
    </Card>
  )
}
