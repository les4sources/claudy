import { Icon } from '../ui'

export type TodoItem = { label: string; detail: string; count: number | null; state: 'todo' | 'waiting' | 'done'; url: string }

// « À faire, dans cet ordre » : les files de `Finance::AccountingTodo`. Rien ne se
// coche à la main : une file qui se remplit repasse à faire toute seule. La
// première à faire porte « Commencer » ; une file qui attend quelqu'un d'autre se
// montre sans compter dans l'avancement.
export function TodoList({ items, guideUrl }: { items: TodoItem[]; guideUrl: string }) {
  const actionable = items.filter((item) => item.state !== 'waiting')
  const current = items.find((item) => item.state === 'todo')
  return (
    <section className="ui-card ui-acc-todo" aria-labelledby="files">
      <div className="ui-card-h">
        <h2 className="ui-h3" id="files">
          <Icon name="list" size={18} />À faire, dans cet ordre
        </h2>
        <span className="ui-muted ui-small">
          {actionable.filter((item) => item.state === 'done').length} sur {actionable.length}
        </span>
      </div>
      <div className="ui-acc-todo-bar" aria-hidden="true">
        {items.map((item) => (
          <span key={item.label} className={item.state === 'done' ? 'is-done' : item === current ? 'is-now' : item.state === 'waiting' ? 'is-wait' : undefined} />
        ))}
      </div>
      <ol className="ui-acc-todo-l">
        {items.map((item, index) => {
          const now = item === current
          return (
            <li key={item.label} data-todo-state={item.state} className={now ? 'is-now' : undefined}>
              <a className="ui-acc-todo-i" href={item.url}>
                {item.state === 'done' ? (
                  <span className="ui-acc-todo-n is-done">
                    <Icon name="check" size={15} />
                    <span className="ui-sr">Fait :</span>
                  </span>
                ) : item.state === 'waiting' ? (
                  <span className="ui-acc-todo-n is-wait" title="Attend quelqu’un d’autre">
                    <Icon name="clock" size={15} />
                  </span>
                ) : (
                  <span className={`ui-acc-todo-n${now ? ' is-now' : ''}`}>{index + 1}</span>
                )}
                <span className="ui-acc-todo-t">
                  <b>{item.label}</b>
                  <small>{item.detail}</small>
                </span>
                {now ? (
                  <span className="ui-btn ui-btn-s ui-btn-p">Commencer</span>
                ) : (
                  <>
                    {item.count !== null && item.count > 0 && item.state !== 'done' && <span className="ui-acc-todo-c">{item.count}</span>}
                    <Icon name="right" size={16} />
                  </>
                )}
              </a>
            </li>
          )
        })}
      </ol>
      <p className="ui-acc-todo-f">
        <a className="ui-card-link" href={guideUrl}>
          Comment s’y prendre ?
        </a>
      </p>
    </section>
  )
}
