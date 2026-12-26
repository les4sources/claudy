// Le centre de notifications. Ouvrir une ligne la marque lue et mène à son
// objet (`NotificationsController#show`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { ActionButton, Card, CheckboxField, Empty, PageHeader, Pagination, Row, Rows, Status } from '../../components/ui'
import { sendVisit } from '../../utils/visits'

type Notification = { id: number; title: string; body: string | null; at: string; read: boolean; href: string }

export type Props = {
  notifications: Notification[]
  unread: number
  byEmail: boolean
  page: number
  pages: number
  total: number
  perPage: number
}

export default function Index({ notifications, unread, byEmail, page, pages, total, perPage }: Props) {
  return (
    <>
      <Head title="Notifications" />
      <PageHeader
        title="Notifications"
        phrase="Quand quelqu’un commente ou change quelque chose qui te concerne."
        waiting={unread > 0 ? [`${unread} notification${unread > 1 ? 's' : ''} à lire`] : []}
        actions={
          unread > 0 && (
            <ActionButton href="/notifications/read_all" icon="check">
              Tout marquer comme lu
            </ActionButton>
          )
        }
      />
      <div className="ui-stack">
        {notifications.length === 0 ? (
          <Empty title="Aucune notification">Tu seras prévenu·e ici quand quelqu’un commentera quelque chose qui te concerne.</Empty>
        ) : (
          <Card title="Les dernières" badge={total}>
            <Rows>
              {notifications.map((notification) => (
                <Row
                  key={notification.id}
                  icon="bell"
                  title={notification.title}
                  href={notification.href}
                  whole
                  sub={[notification.body, notification.at]}
                  status={!notification.read && <Status kind="todo" label="Non lue" />}
                />
              ))}
            </Rows>
          </Card>
        )}
        <Pagination page={page} pages={pages} total={total} perPage={perPage} hrefFor={(n) => `/notifications?page=${n}`} />
        <Card title="Par email">
          <ByEmail on={byEmail} />
        </Card>
      </div>
    </>
  )
}

// Cocher EST la validation ; refusé ou coupé, la case revient où elle était.
function ByEmail({ on }: { on: boolean }) {
  const [checked, setChecked] = useState(on)
  const save = (value: boolean) => {
    setChecked(value)
    sendVisit('patch', '/notifications/preferences', { user: { notify_by_email: value ? '1' : '0' } }).catch(() => setChecked(!value))
  }
  return (
    <CheckboxField
      label="Recevoir aussi mes notifications par email"
      hint="Un email par notification, au moment où elle arrive. Aucun résumé quotidien."
      checked={checked}
      onChange={(event) => save(event.target.checked)}
    />
  )
}
