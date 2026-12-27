// L'invitation à installer Claudy (redesign, Michael 2026-10-29), discrète, sur
// Aujourd'hui. Elle ne se montre que là où l'installation est possible : sous
// Android, quand Chrome l'a proposée (`beforeinstallprompt`, gardé par
// `utils/pwa.js`) ; sur iPhone et iPad dans Safari, avec le geste à faire.
// Jamais dans l'app déjà installée ; « Plus tard » la referme pour de bon.
import { useEffect, useState } from 'react'

import { Button } from '../ui'

const DISMISSED_KEY = 'claudy:install-dismissed'

type InstallPrompt = Event & { prompt: () => void; userChoice: Promise<unknown> }
type InstallWindow = Window & { claudyInstallPrompt?: InstallPrompt | null }

export function InstallInvite() {
  const [way, setWay] = useState<'button' | 'gesture' | null>(null)

  useEffect(() => {
    const refresh = () => setWay(installWay())
    refresh()
    window.addEventListener('claudy:installable', refresh)
    window.addEventListener('claudy:installed', refresh)
    return () => {
      window.removeEventListener('claudy:installable', refresh)
      window.removeEventListener('claudy:installed', refresh)
    }
  }, [])

  if (!way) return null

  const install = async () => {
    const host = window as InstallWindow
    const prompt = host.claudyInstallPrompt
    if (!prompt) return
    prompt.prompt()
    await prompt.userChoice.catch(() => null)
    host.claudyInstallPrompt = null
    setWay(installWay())
  }

  const dismiss = () => {
    try {
      localStorage.setItem(DISMISSED_KEY, '1')
    } catch {
      // Navigation privée : elle reviendra, tant pis.
    }
    setWay(null)
  }

  return (
    <div className="ui-install">
      <img className="ui-install-i" src="/icons/claudy-96.png" alt="" width={44} height={44} />
      <div className="ui-install-t">
        <b>Claudy sur ton téléphone</b>
        <p>
          {way === 'button'
            ? 'Une icône sur l’écran d’accueil, qui s’ouvre en une seconde et se relit sans réseau.'
            : 'Dans Safari, touche Partager puis « Sur l’écran d’accueil ».'}
        </p>
      </div>
      <div className="ui-install-a">
        {way === 'button' && (
          <Button small variant="primary" onClick={install}>
            Installer
          </Button>
        )}
        <Button small onClick={dismiss}>
          Plus tard
        </Button>
      </div>
    </div>
  )
}

function installWay(): 'button' | 'gesture' | null {
  if (installed() || dismissed()) return null
  if ((window as InstallWindow).claudyInstallPrompt) return 'button'
  return isIos() ? 'gesture' : null
}

function installed(): boolean {
  return window.matchMedia?.('(display-mode: standalone)').matches || (navigator as { standalone?: boolean }).standalone === true
}

function dismissed(): boolean {
  try {
    return localStorage.getItem(DISMISSED_KEY) === '1'
  } catch {
    return false
  }
}

// iPadOS se présente comme un Mac : on le reconnaît à l'écran tactile.
function isIos(): boolean {
  const agent = navigator.userAgent
  return /iPhone|iPad|iPod/.test(agent) || (/Macintosh/.test(agent) && navigator.maxTouchPoints > 1)
}
