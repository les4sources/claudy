import { Head, usePage } from '@inertiajs/react'
import { useEffect, useLayoutEffect, useState, type ReactNode } from 'react'

import { Messenger } from '../messages/Messenger'
import { Avatar, Flash, IconButton } from '../ui'
import { OfflineBanner } from './OfflineBanner'
import { Palette } from './Palette'
import { ShellLink } from './ShellLink'
import { Sidebar } from './Sidebar'
import { Subnavs } from './Subnavs'
import { TabBar } from './TabBar'
import type { Shell as ShellProps } from './types'

// La coquille de Claudy, posée autour de TOUS les écrans React par
// `createInertiaApp` (entrypoints/inertia.tsx) : barre latérale, onglets de
// section, recherche, messages flash. Elle reste en place d'un écran à l'autre ;
// ce qu'elle montre vient de `Shell::Props`, à jour à chaque visite.
export function Shell({ children }: { children: ReactNode }) {
  const { shell } = usePage().props
  if (!shell) return <>{children}</>
  return <Frame shell={shell}>{children}</Frame>
}

function Frame({ shell, children }: { shell: ShellProps; children: ReactNode }) {
  const [searching, setSearching] = useState(false)
  const { searchUrl } = shell
  useSearchShortcut(() => setSearching((open) => !open))

  // La carte tient dans la hauteur de l'écran, rien ne défile autour d'elle.
  useLayoutEffect(() => {
    document.body.classList.toggle('ui-v2-map', shell.fullScreen)
  }, [shell.fullScreen])

  return (
    <div className="ui-app">
      {/* Le titre de l'onglet du navigateur, quand l'écran n'a pas le sien. */}
      <Head title={shell.title} />
      <Sidebar shell={shell} onSearch={searchUrl ? () => setSearching(true) : undefined} />
      <div className="ui-main">
        <header className="ui-mtop">
          <span className="ui-mtop-t">{shell.title}</span>
          {searchUrl && <IconButton icon="search" label="Chercher" onClick={() => setSearching(true)} />}
          <ShellLink className="ui-mtop-me" href={shell.account.dashboardUrl} aria-label="Mon tableau de bord">
            <Avatar person={shell.account.person} small />
          </ShellLink>
        </header>
        <OfflineBanner />
        <Subnavs bars={shell.subnavs} />
        <main className={shell.fullScreen ? 'ui-map-main' : 'ui-page'}>
          <Flash />
          {children}
          {!shell.fullScreen && (
            <footer className="ui-foot">
              <b>Claudy</b>, l’app <a href="https://github.com/les4sources/claudy">open source</a> des 4 Sources
            </footer>
          )}
        </main>
      </div>
      <TabBar shell={shell} />
      {searching && searchUrl && <Palette url={searchUrl} onClose={() => setSearching(false)} />}
      {shell.messenger && <Messenger />}
    </div>
  )
}

// ⌘K ou Ctrl+K, de partout.
function useSearchShortcut(toggle: () => void) {
  useEffect(() => {
    const listen = (event: globalThis.KeyboardEvent) => {
      if (!(event.metaKey || event.ctrlKey) || event.altKey || event.key.toLowerCase() !== 'k') return
      event.preventDefault()
      toggle()
    }
    window.addEventListener('keydown', listen)
    return () => window.removeEventListener('keydown', listen)
    // `toggle` ne lit aucun état : le premier suffit.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])
}
