import type { PendingVisit } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'

import { Confirm } from './Dialog'

// Quitter un FORMULAIRE EN PAGE sans avoir enregistré : on demande d'abord.
// Dans une fenêtre, `Dialog` s'en charge.
//
//   const form = useForm({ … })
//   return <><UnsavedGuard dirty={form.isDirty} /> … </>
//
// Deux portes de sortie : une visite Inertia (la question dans le style de
// l'app) et le départ complet (lien Slim, fermeture, rechargement), où seul le
// navigateur peut demander. L'envoi du formulaire et les gestes de la page
// passent sans question.
export function UnsavedGuard({ dirty }: { dirty: boolean }) {
  const [pending, setPending] = useState<PendingVisit | null>(null)
  const leaving = useRef(false)

  useEffect(() => {
    if (!dirty) return
    const unload = (event: BeforeUnloadEvent) => {
      if (!leaving.current) event.preventDefault()
    }
    window.addEventListener('beforeunload', unload)
    const off = router.on('before', (event) => {
      const visit = event.detail.visit
      if (leaving.current || visit.prefetch || visit.method !== 'get' || visit.url.pathname === window.location.pathname) return
      setPending(visit)
      return false
    })
    return () => {
      window.removeEventListener('beforeunload', unload)
      off()
    }
  }, [dirty])

  return (
    <Confirm
      open={pending !== null}
      title="Quitter sans enregistrer ?"
      confirmLabel="Quitter sans enregistrer"
      cancelLabel="Continuer"
      danger
      onConfirm={() => {
        if (!pending) return
        leaving.current = true
        router.visit(pending.url, { preserveScroll: pending.preserveScroll, preserveState: pending.preserveState, replace: pending.replace })
      }}
      onCancel={() => setPending(null)}
    >
      Tu as des changements non enregistrés ; ils seront perdus.
    </Confirm>
  )
}
