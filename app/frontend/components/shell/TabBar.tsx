import { useState } from 'react'

import { Icon, IconButton, Overlay } from '../ui'
import { AccountMenu } from './AccountMenu'
import { Count } from './Count'
import { ShellLink } from './ShellLink'
import type { Shell } from './types'

// Les onglets du téléphone : les destinations du quotidien au pouce, tout le
// reste dans « Plus », une feuille ouverte depuis le bas.
export function TabBar({ shell }: { shell: Shell }) {
  const [open, setOpen] = useState(false)
  const close = () => setOpen(false)
  const entries = [...shell.groups.flatMap((group) => group.entries), ...shell.footer]
  const tabs = shell.tabKeys.flatMap((key) => entries.find((entry) => entry.key === key) ?? [])
  const more = entries.filter((entry) => !shell.tabKeys.includes(entry.key))

  return (
    <nav className="ui-tabbar" aria-label="Navigation principale">
      {tabs.map((entry) => (
        <ShellLink key={entry.key} href={entry.url} aria-current={entry.current ? 'page' : undefined}>
          <span className="ui-ti">
            <Icon name={entry.icon} />
          </span>
          {entry.label}
          <Count value={entry.count} />
        </ShellLink>
      ))}
      <button type="button" aria-haspopup="dialog" aria-current={more.some((entry) => entry.current) ? 'page' : undefined} onClick={() => setOpen(true)}>
        <span className="ui-ti">
          <Icon name="grid" />
        </span>
        Plus
      </button>
      {open && (
        <Overlay className="ui-more" label="Plus" onClose={close}>
          <div className="ui-more-sheet">
            <span className="ui-grab" aria-hidden="true" />
            <div className="ui-more-head">
              <b>Tout Claudy</b>
              <IconButton icon="x" label="Fermer" onClick={close} />
            </div>
            <div className="ui-tiles">
              {more.map((entry) => (
                <ShellLink key={entry.key} className="ui-tile" href={entry.url} aria-current={entry.current ? 'page' : undefined} onClick={close}>
                  <Icon name={entry.icon} size={22} />
                  <span>{entry.label}</span>
                  <Count value={entry.count} />
                </ShellLink>
              ))}
            </div>
            <AccountMenu account={shell.account} onLeave={close} />
          </div>
        </Overlay>
      )}
    </nav>
  )
}
