// Une section de la page Cuisine : ses demandes en tableau (une carte par ligne
// sur téléphone, règles `.ui-kt-table`), ou en cartes quand elle ne demande rien
// à la cuisine. « Prévu » se lit jour par jour, avec les couverts du jour.
import { Fragment, type ReactNode } from 'react'

import { Avatar, Badge, Icon, Money, OPEN_STAY, Status, Tooltip } from '../ui'
import { OrderActions } from './OrderActions'
import type { ColumnKey, Order, Person, Section } from './types'

export function BoardSection({ section, people, staySearchUrl, footer }: { section: Section; people: Person[]; staySearchUrl: string; footer?: ReactNode }) {
  const titleId = `kt-${section.status}`
  const actions = (order: Order) => <OrderActions order={order} people={people} staySearchUrl={staySearchUrl} />
  const empty = section.groups.length === 0
  return (
    <section className="ui-kt-sec" id={`section-${section.status}`} aria-labelledby={titleId}>
      <div className="ui-kt-sh">
        {section.pill && <Status {...section.pill} />}
        <h2 className="ui-kt-count" id={titleId}>
          {section.title}
          {section.pill && <span className="ui-sr"> : {section.pill.label}</span>}
        </h2>
        {section.hint && <p>{section.hint}</p>}
      </div>
      {empty && <p className="ui-empty">Rien pour l’instant.</p>}
      {!empty && section.layout === 'cards' && (
        <ul className="ui-kt-cards">
          {section.groups.flatMap((group) => group.orders).map((order) => (
            <li key={order.id} id={`order-${order.id}`} className="ui-kt-card">
              <div className="ui-kt-card-d">
                <b>{order.date.main}</b>
                <small>{order.date.sub}</small>
              </div>
              <div className="ui-kt-card-m">
                <b>
                  {order.client} · {order.people} couvert{(order.people ?? 0) > 1 ? 's' : ''}
                </b>
                <p>{order.explanation}</p>
              </div>
              {actions(order)}
            </li>
          ))}
        </ul>
      )}
      {!empty && section.layout === 'table' && (
        <div className="ui-card ui-kt-wrap">
          <table className="ui-kt-table">
            <thead>
              <tr>
                {section.columns.map((column) => (
                  <th key={column.key} scope="col" className={`is-${column.key.replace('_', '-')}`}>
                    {column.title || <span className="ui-sr">Actions</span>}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {section.groups.map((group) => (
                <Fragment key={group.key}>
                  {group.title && (
                    <tr className="ui-kt-day">
                      <th colSpan={section.columns.length} scope="rowgroup">
                        <b>{group.title}</b>
                        <span>{group.detail}</span>
                      </th>
                    </tr>
                  )}
                  {group.orders.map((order) => (
                    <tr key={order.id} id={`order-${order.id}`} className={order.muted ? 'is-muted' : undefined}>
                      {section.columns.map((column) => (
                        <td key={column.key} className={`is-${column.key.replace('_', '-')}`}>
                          {column.key === 'actions' ? actions(order) : <Cell column={column.key} order={order} />}
                        </td>
                      ))}
                    </tr>
                  ))}
                </Fragment>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {!empty && footer}
    </section>
  )
}

function Cell({ column, order }: { column: Exclude<ColumnKey, 'actions'>; order: Order }): ReactNode {
  switch (column) {
    case 'date':
      return (
        <>
          <b>{order.date.main}</b>
          {order.date.sub && <small>{order.date.sub}</small>}
        </>
      )
    case 'moment':
      return <b>{order.moment ?? '—'}</b>
    case 'client':
      return order.stay ? (
        <>
          <a className="ui-kt-who" href={order.stay.url} {...OPEN_STAY}>
            {order.client}
          </a>
          <small>séjour #{order.stay.id}</small>
        </>
      ) : (
        <>
          <b className="ui-kt-who">{order.client}</b>
          <small>{order.origin}</small>
        </>
      )
    case 'kind':
      return (
        <>
          {order.label} {order.trio && <Badge>formule trio</Badge>}
          {order.warnings.length > 0 && (
            <Tooltip text={`${order.warnings.join('. ')}.`}>
              <button type="button" className="ui-kt-warn" aria-label="À savoir">
                <Icon name="bell" size={14} />
              </button>
            </Tooltip>
          )}
          {order.notes && (
            <small className="ui-kt-notes" title={order.notes}>
              {order.notes}
            </small>
          )}
        </>
      )
    case 'people':
      return (
        <>
          <b>{order.people}</b> couv.
        </>
      )
    case 'responsible':
      return order.responsible ? (
        <span className="ui-kt-person">
          <Avatar person={order.responsible} small />
          {order.responsible.name}
        </span>
      ) : (
        <span className="ui-kt-none">Personne n’est désigné</span>
      )
    case 'requested_at':
      return (
        <>
          <span className="ui-kt-lbl">Demandée le </span>
          <span className={order.stale ? 'ui-kt-stale' : undefined}>{order.requestedAt}</span>
        </>
      )
    case 'client_status':
      return <Status {...order.clientStatus} />
    case 'reason':
      return order.reason ?? '—'
    case 'price':
      return <Money cents={order.priceCents ?? 0} />
    case 'waiting_for':
      return order.waitingFor ?? <span className="ui-kt-none">Quelqu’un qui s’en charge</span>
  }
}
