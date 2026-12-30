import { useEffect, useRef, useState } from 'react'

import { sendVisit } from '../../utils/visits'

// Un envoi à la fois, et l'écran sait s'il est en route. Rend vrai quand Rails a
// dit oui ; un refus ou une coupure se lit dans le bandeau (`Flash`).
export function useSend() {
  const [busy, setBusy] = useState(false)
  const gone = useRef(false)
  useEffect(() => {
    gone.current = false
    return () => {
      gone.current = true
    }
  }, [])

  const send = async (...visit: Parameters<typeof sendVisit>): Promise<boolean> => {
    if (busy) return false
    setBusy(true)
    try {
      await sendVisit(...visit)
      return true
    } catch {
      return false
    } finally {
      if (!gone.current) setBusy(false)
    }
  }
  return { busy, send }
}
