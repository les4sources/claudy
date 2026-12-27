import { router } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { Icon } from '../ui'

// Le bandeau « Hors ligne » (redesign, Michael 2026-10-29). Deux cas :
// - la page est une COPIE servie par le service worker (`data-offline-copy` sur
//   <body>, l'heure de la copie) : on dit de quand datent les données ;
// - le réseau tombe pendant qu'on lit : la page reste lisible, mais rien ne
//   s'enregistre tant qu'il manque.
export function OfflineBanner() {
  const [copy, setCopy] = useState(() => document.body.dataset.offlineCopy)
  const [online, setOnline] = useState(() => navigator.onLine !== false)

  useEffect(() => {
    const update = () => setOnline(navigator.onLine !== false)
    window.addEventListener('online', update)
    window.addEventListener('offline', update)
    // Un écran reçu de Rails remplace la copie : ses données sont fraîches.
    const off = router.on('success', () => {
      delete document.body.dataset.offlineCopy
      setCopy(undefined)
    })
    return () => {
      window.removeEventListener('online', update)
      window.removeEventListener('offline', update)
      off()
    }
  }, [])

  if (!copy && online) return null
  return (
    <div className="ui-offline" role="status">
      <Icon name="offline" size={18} />
      <p>
        <b>Hors ligne</b> ·{' '}
        {copy
          ? `données de ${when(new Date(copy))}. Rien ne s’enregistre tant que le réseau manque.`
          : 'la page reste lisible, mais rien ne s’enregistre tant que le réseau manque.'}
      </p>
    </div>
  )
}

function when(date: Date): string {
  const time = `${date.getHours()}h${String(date.getMinutes()).padStart(2, '0')}`
  if (date.toDateString() === new Date().toDateString()) return time
  return `${date.toLocaleDateString('fr-BE', { weekday: 'long', day: 'numeric', month: 'long' })}, ${time}`
}
