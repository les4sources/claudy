// LE GUIDE DE LA COMPTABILITÉ (Michael, 2026-10-17), pour la personne qui
// démarre : comprendre le circuit, savoir quoi faire et quand, retrouver un mot.
// Le texte vient de `Finance::Guide` (`Finance::GuideController#show`).
import { Head } from '@inertiajs/react'
import { useDeferredValue, useState } from 'react'

import { Card, Empty, PageHeader, TextField } from '../../../components/ui'
import { fold } from '../../../utils/fold'

type Term = { key: string; word: string; definition: string }

export type Props = {
  circuit: { title: string; text: string }[]
  routine: { rhythm: string; tasks: { label: string; url: string }[] }[]
  terms: Term[]
}

const RULES = [
  ['Tu ne tapes jamais un débit ou un crédit', 'Tu décris un fait (ce paiement règle cette facture) et Claudy écrit la comptabilité.'],
  ['Rien ne s’efface', 'Une erreur se corrige par l’opération inverse (on contre-passe) : l’historique reste lisible.'],
  ['Dans le doute, commente et passe', 'Une ligne qu’on ne comprend pas peut attendre : laisse un commentaire, quelqu’un saura.'],
]

export default function Show({ circuit, routine, terms }: Props) {
  return (
    <>
      <Head title="Guide de la comptabilité" />
      <PageHeader
        dense
        title="Guide de la comptabilité"
        phrase="Tu démarres ? Comment l’argent circule dans Claudy, ce que tu fais chaque semaine et chaque mois, et les mots que tu croiseras."
      />
      <div className="ui-stack">
        <Card title="Comment l’argent circule">
          <ol className="ui-bk-circuit">
            {circuit.map((step, index) => (
              <li key={step.title}>
                <span className="ui-acc-todo-n" aria-hidden="true">
                  {index + 1}
                </span>
                <b>{step.title}</b>
                <p>{step.text}</p>
              </li>
            ))}
          </ol>
          <ul className="ui-bk-rules">
            {RULES.map(([title, text]) => (
              <li key={title}>
                <b>{title}</b>
                <p>{text}</p>
              </li>
            ))}
          </ul>
        </Card>
        <Card title="Ta routine">
          <div className="ui-bk-cols">
            {routine.map(({ rhythm, tasks }) => (
              <section key={rhythm} aria-label={rhythm}>
                <h3 className="ui-h3">{rhythm}</h3>
                <ol className="ui-bk-tasks">
                  {tasks.map((task) => (
                    <li key={task.label}>
                      <a href={task.url}>{task.label}</a>
                    </li>
                  ))}
                </ol>
              </section>
            ))}
          </div>
        </Card>
        <Glossary terms={terms} />
      </div>
    </>
  )
}

function Glossary({ terms }: { terms: Term[] }) {
  const [text, setText] = useState('')
  const query = useDeferredValue(fold(text).trim())
  const shown = query ? terms.filter((term) => fold(`${term.word} ${term.definition}`).includes(query)) : terms
  return (
    <Card title="Lexique" badge={shown.length}>
      <div className="ui-stack">
        <TextField label="Chercher un mot" hideLabel type="search" placeholder="Chercher un mot…" value={text} onChange={(event) => setText(event.target.value)} />
        {shown.length === 0 && <Empty>Aucun mot du lexique ne contient « {text} ».</Empty>}
        <dl className="ui-bk-terms">
          {shown.map((term) => (
            <div key={term.key} id={term.key}>
              <dt>{term.word}</dt>
              <dd>{term.definition}</dd>
            </div>
          ))}
        </dl>
      </div>
    </Card>
  )
}
