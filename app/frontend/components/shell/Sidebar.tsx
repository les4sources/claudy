import { useState, type FocusEvent, type MouseEvent } from 'react'

import logo from '../../images/les-4-sources-logo-seul-blanc.png'
import { Icon } from '../ui'
import { AccountMenu } from './AccountMenu'
import { Count } from './Count'
import { ShellLink } from './ShellLink'
import type { NavEntry, Shell } from './types'

// La barre latérale (redesign, Michael 2026-10-24) : toujours en icônes seules
// depuis le 2026-12-22. Une infobulle dit chaque entrée au survol ou au focus,
// les libellés restent lus par les lecteurs d'écran.
export function Sidebar({ shell, onSearch }: { shell: Shell; onSearch?: () => void }) {
  const [tip, setTip] = useState<{ text: string; top: number; left: number } | null>(null)

  // En `fixed`, posée à hauteur de l'entrée : la barre défile et couperait une
  // bulle posée dedans.
  const show = (event: MouseEvent | FocusEvent) => {
    const item = (event.target as Element).closest<HTMLElement>('[data-tip]')
    // Menu du compte ouvert : la bulle du nom se poserait sur « Me déconnecter ».
    if (!item || item.closest('details[open]')) return
    const box = item.getBoundingClientRect()
    setTip({ text: item.dataset.tip ?? '', top: box.top + box.height / 2, left: box.right + 12 })
  }
  const hide = () => setTip(null)

  return (
    <nav className="ui-side" aria-label="Navigation principale" onMouseOver={show} onFocus={show} onMouseLeave={hide} onBlur={hide} onClick={hide} onScroll={hide}>
      <ShellLink className="ui-brand" href={shell.homeUrl} data-tip="Claudy">
        <img className="ui-brand-mark" src={logo} alt="Claudy" />
      </ShellLink>
      {onSearch && (
        <button type="button" className="ui-side-search" data-tip="Chercher (⌘K)" onClick={onSearch}>
          <Icon name="search" size={18} />
          <span className="ui-nav-t">Chercher…</span>
        </button>
      )}
      <div className="ui-nav">
        {shell.groups.map((group, index) => (
          <div key={group.label ?? index} className="ui-nav-g" {...(group.label && { role: 'group', 'aria-label': group.label })}>
            <Entries entries={group.entries} />
          </div>
        ))}
      </div>
      <div className="ui-nav ui-side-foot">
        <Entries entries={shell.footer} />
        <AccountMenu account={shell.account} />
      </div>
      {tip && (
        <div className="ui-tip" role="tooltip" style={{ top: tip.top, left: tip.left }}>
          {tip.text}
        </div>
      )}
    </nav>
  )
}

function Entries({ entries }: { entries: NavEntry[] }) {
  return entries.map((entry) => (
    <ShellLink
      key={entry.key}
      href={entry.url}
      aria-current={entry.current ? 'page' : undefined}
      data-tip={entry.count ? `${entry.label} · ${entry.count} à traiter` : entry.label}
    >
      <Icon name={entry.icon} />
      <span className="ui-nav-t">{entry.label}</span>
      <Count value={entry.count} />
    </ShellLink>
  ))
}
