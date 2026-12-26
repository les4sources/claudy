// COMPTABILITÉ, « À faire » (Michael, 2026-11-12) : la page des comptables. Les
// files dans l'ordre du circuit, ce que la loi demande sous 30 jours, la caisse
// et les repères. Rendu par `Finance::AccountingController#index`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { TodoList, type TodoItem } from '../../../components/finance/TodoList'
import { Icon, PageHeader } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Deadline = { id: number; title: string; entity: string; late: boolean; date: string; url: string }

export type Props = {
  guide: GuideProps
  todo: TodoItem[]
  deadlines: Deadline[]
  cash: { cents: number | null; note: string; stale: boolean; url: string }
  references: { label: string; url: string; count: number | null }[]
  urls: { guide: string; deadlines: string }
}

export default function Index({ guide, todo, deadlines, cash, references, urls }: Props) {
  return (
    <>
      <Head title="À faire" />
      <PageHeader dense title="À faire" phrase="Les files de travail dans l’ordre du circuit : commence par la première qui n’est pas à jour." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-adm-work ui-acc-work">
          <TodoList items={todo} guideUrl={urls.guide} />
          <div className="ui-acc-side">
            <section className={`ui-card${deadlines.some((deadline) => deadline.late) ? ' is-warn' : ''}`} aria-labelledby="echeances">
              <div className="ui-card-h">
                <h2 className="ui-h3" id="echeances">
                  <Icon name="calendar" size={18} />
                  Échéances légales sous 30 jours
                </h2>
                <a className="ui-card-link" href={urls.deadlines}>
                  Tout voir
                </a>
              </div>
              {deadlines.length > 0 ? (
                <ul className="ui-acc-owed-l">
                  {deadlines.map((deadline) => (
                    <li key={deadline.id}>
                      <a href={deadline.url}>
                        <span>
                          {deadline.title}
                          <small>{deadline.entity}</small>
                        </span>
                        {deadline.late ? <b className="ui-acc-late">en retard</b> : <b>{deadline.date}</b>}
                      </a>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="ui-card-b ui-muted ui-small">Rien à déclarer dans les 30 jours.</p>
              )}
            </section>
            <a className={`ui-card ui-acc-stat${cash.stale ? ' is-warn' : ''}`} href={cash.url}>
              <span className="ui-acc-stat-l">Caisse du bar</span>
              <b>{cash.cents === null ? '—' : formatCents(cash.cents)}</b>
              <span className="ui-acc-stat-s">{cash.note}</span>
            </a>
            <nav className="ui-acc-refs" aria-label="Repères">
              {references.map((reference) => (
                <a key={reference.url} href={reference.url}>
                  {reference.label}
                  {reference.count !== null && <span> {reference.count}</span>}
                </a>
              ))}
            </nav>
          </div>
        </div>
      </div>
    </>
  )
}
