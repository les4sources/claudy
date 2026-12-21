import { Fragment, type ReactNode } from 'react'

import { frenchSpaces } from '../../utils/french_spaces'

// Un texte du catalogue : espaces insécables, et `du code` entre accents graves.
export function Prose({ text }: { text: string }) {
  return (
    <>
      {text.split('`').map((part, index) => (
        <Fragment key={index}>{index % 2 ? <code className="ui-code">{part}</code> : frenchSpaces(part)}</Fragment>
      ))}
    </>
  )
}

// Un exemple du catalogue : un titre, ce qu'il montre, le rendu, et la ligne
// de code qui le produit.
export function Specimen({
  title,
  note,
  code,
  children,
  plain = false,
}: {
  title: string
  note?: ReactNode
  code?: string
  children: ReactNode
  plain?: boolean
}) {
  return (
    <section className="ds-spec">
      <div className="ds-spec-h">
        <h2 className="ds-spec-t">{frenchSpaces(title)}</h2>
        {note && <p className="ds-spec-n">{typeof note === 'string' ? <Prose text={note} /> : note}</p>}
      </div>
      <div className={`ds-spec-b${plain ? ' is-plain' : ''}`}>{children}</div>
      {code && (
        <pre className="ds-spec-c">
          <code>{code}</code>
        </pre>
      )}
    </section>
  )
}

// Une rangée d'exemples côte à côte, chacun avec sa légende.
export function Variants({ children }: { children: ReactNode }) {
  return <div className="ds-vars">{children}</div>
}

export function Variant({ label, children }: { label: string; children: ReactNode }) {
  return (
    <figure className="ds-var">
      <div className="ds-var-b">{children}</div>
      <figcaption>{label}</figcaption>
    </figure>
  )
}

// Ce que dit le design system sur ce bloc : à faire, à ne pas faire.
export function Rules({ dos, donts }: { dos: string[]; donts?: string[] }) {
  return (
    <div className="ds-rules">
      <div className="ds-rule is-do">
        <p className="ds-rule-t">À faire</p>
        <ul>
          {dos.map((rule) => (
            <li key={rule}>
              <Prose text={rule} />
            </li>
          ))}
        </ul>
      </div>
      {donts && (
        <div className="ds-rule is-dont">
          <p className="ds-rule-t">À éviter</p>
          <ul>
            {donts.map((rule) => (
              <li key={rule}>
              <Prose text={rule} />
            </li>
            ))}
          </ul>
        </div>
      )}
    </div>
  )
}
