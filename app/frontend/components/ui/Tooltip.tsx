import { useId, useState, type ReactNode } from 'react'

// Une INFOBULLE : une précision courte sur un bouton-icône ou un terme
// (« 489100 : Bons cadeaux à honorer »). Au survol ET au clavier (focus) ;
// jamais une information indispensable, qui doit rester écrite à l'écran.
export function Tooltip({ text, children }: { text: string; children: ReactNode }) {
  const id = useId()
  const [shown, setShown] = useState(false)
  return (
    <span
      className="ui-tt-w"
      onMouseEnter={() => setShown(true)}
      onMouseLeave={() => setShown(false)}
      onFocus={() => setShown(true)}
      onBlur={() => setShown(false)}
      onKeyDown={(event) => event.key === 'Escape' && setShown(false)}
      aria-describedby={id}
    >
      {children}
      <span role="tooltip" id={id} className="ui-tt" hidden={!shown}>
        {text}
      </span>
    </span>
  )
}

// Un terme expliqué : souligné en pointillés, sa définition en infobulle.
export function Term({ children, definition }: { children: ReactNode; definition: string }) {
  return (
    <Tooltip text={definition}>
      <span className="ui-term" tabIndex={0}>
        {children}
      </span>
    </Tooltip>
  )
}
