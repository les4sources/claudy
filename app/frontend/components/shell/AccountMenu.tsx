import { useEffect, useRef } from 'react'

import { submitNativeForm } from '../../utils/native_form'
import { Avatar, Icon } from '../ui'
import { ShellLink } from './ShellLink'
import type { Account } from './types'

// Le compte connecté, son espace et la déconnexion. Un `<details>` natif, qui se
// referme au choix, au clic à côté et à Échap.
export function AccountMenu({ account, onLeave }: { account: Account; onLeave?: () => void }) {
  const details = useRef<HTMLDetailsElement>(null)
  const close = () => details.current?.removeAttribute('open')

  useEffect(() => {
    const outside = (event: globalThis.MouseEvent) => {
      if (!details.current?.contains(event.target as Node)) close()
    }
    document.addEventListener('mousedown', outside)
    return () => document.removeEventListener('mousedown', outside)
  }, [])

  return (
    <details
      ref={details}
      className="ui-me"
      onKeyDown={(event) => {
        if (event.key !== 'Escape' || !details.current?.open) return
        event.preventDefault()
        event.stopPropagation()
        close()
        details.current.querySelector('summary')?.focus()
      }}
    >
      <summary data-tip={account.person.name}>
        <Avatar person={account.person} />
        <span className="ui-me-t">
          <b>{account.person.name}</b>
          <span>{account.roles}</span>
        </span>
      </summary>
      <div className="ui-me-menu">
        {account.links.map((link) => (
          <ShellLink
            key={link.url}
            className="ui-me-item"
            href={link.url}
            onClick={() => {
              close()
              onLeave?.()
            }}
          >
            <Icon name={link.icon} size={18} />
            <span>{link.label}</span>
          </ShellLink>
        ))}
        {/* Un vrai formulaire : la page de connexion n'est pas un écran React. */}
        <button type="button" className="ui-me-item" onClick={() => submitNativeForm(account.signOutUrl, 'delete')}>
          <Icon name="logout" size={18} />
          <span>Me déconnecter</span>
        </button>
      </div>
    </details>
  )
}
