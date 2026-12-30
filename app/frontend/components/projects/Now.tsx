// L'essentiel d'un projet : ce qu'il y a pour toi, ce qui a bougé, ce qu'on a
// décidé. Un projet vide dit par où commencer.
import { Link } from '@inertiajs/react'

import { Avatar, Icon } from '../ui'
import { ForYou } from './Tasks'
import type { AddKind } from './AddBar'
import type { Essentials, FeedRow, TaskGroup } from './types'
import { authorName, told } from './words'

export function Now({ now, groups, freeUrl, editUrl, onStart }: { now: Essentials; groups: TaskGroup[]; freeUrl: string; editUrl: string; onStart: (kind: AddKind) => void }) {
  if (now.empty) return <Start editUrl={editUrl} onStart={onStart} />
  return (
    <>
      <ForYou groups={groups} freeUrl={freeUrl} />
      {now.news.length > 0 && <Feed title={`Depuis ta dernière visite, ${now.lastVisit}`} rows={now.news} fresh />}
      {now.decisions.length > 0 && (
        <section className="pj-sec">
          <h2 className="pj-h2">Ce qu’on a décidé</h2>
          <ul className="pj-list">
            {now.decisions.map((decision) => (
              <li key={decision.id}>
                <Link className="pj-row pj-dec" href={decision.url}>
                  <Icon name="check" size={20} />
                  <strong className="pj-row-m">{decision.title}</strong>
                  <span className="pj-when">{decision.at}</span>
                </Link>
              </li>
            ))}
          </ul>
        </section>
      )}
      {now.earlier.length > 0 && <Feed title={now.news.length > 0 ? 'Plus tôt' : 'Ce qui a bougé'} rows={now.earlier} />}
    </>
  )
}

function Feed({ title, rows, fresh = false }: { title: string; rows: FeedRow[]; fresh?: boolean }) {
  return (
    <section className="pj-sec">
      <h2 className="pj-h2">{title}</h2>
      <ul className="pj-list">
        {rows.map((row, index) => {
          const body = (
            <>
              <Avatar person={row.who} />
              <span className="pj-row-m">
                <span>
                  {!row.who.me && <strong>{authorName(row.who)} </strong>}
                  {told(row.who, row.verb)} {row.what && <strong>{row.what}</strong>}
                </span>
                {row.quote && <q>{row.quote}</q>}
              </span>
              <span className="pj-when">{row.at}</span>
            </>
          )
          return (
            <li key={index} className={fresh ? 'is-new' : undefined}>
              {row.url ? (
                <Link className="pj-row" href={row.url}>
                  {body}
                </Link>
              ) : (
                <div className="pj-row">{body}</div>
              )}
            </li>
          )
        })}
      </ul>
    </section>
  )
}

function Start({ editUrl, onStart }: { editUrl: string; onStart: (kind: AddKind) => void }) {
  return (
    <section className="pj-sec">
      <h2 className="pj-h2">Par où commencer ?</h2>
      <ul className="pj-list pj-start">
        <li>
          <button type="button" onClick={() => onStart('note')}>
            <strong>Dis pourquoi</strong>
            <span>Une note de quelques lignes : ce qu’on veut mettre en place, et pour qui.</span>
            <Icon name="right" size={18} />
          </button>
        </li>
        <li>
          <button type="button" onClick={() => onStart('task')}>
            <strong>Pose la première tâche</strong>
            <span>La plus petite chose qui ferait avancer le projet cette semaine.</span>
            <Icon name="right" size={18} />
          </button>
        </li>
        <li>
          <Link href={editUrl}>
            <strong>Trouve quelqu’un pour le porter avec toi</strong>
            <span>Un projet porté à deux s’arrête moins souvent.</span>
            <Icon name="right" size={18} />
          </Link>
        </li>
      </ul>
    </section>
  )
}
