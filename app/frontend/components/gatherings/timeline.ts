// Le temps qui passe en mode réunion (Michael 2026-12-17, variante A de la
// maquette) : une bande au bas de l'en-tête qui se remplit du début à la fin
// prévue, le temps restant en clair, et deux repères de rythme : où en est
// l'ordre du jour par rapport à l'horloge, et combien de minutes il reste par
// point. Calculs purs, testés à part ; l'heure est celle du navigateur.

export type ClockPhase = 'before' | 'running' | 'last' | 'over'

export type MeetingClock = {
  phase: ClockPhase
  clock: string // « 10 h 27 »
  text: string // « il reste 1 h 33 · fin à 12 h »
  pct: number // part du temps écoulé, de 0 à 100
  agendaPct: number // part des points traités, de 0 à 100
  hours: { label: string; at: number }[] // heures pleines entre le début et la fin
  startLabel: string
  endLabel: string
  pace: { kind: 'ok' | 'late'; label: string } | null
  rhythm: { kind: 'calm' | 'tight' | 'over' | 'done'; text: string } | null
}

// Au-delà, ce n'est plus une réunion mais un chantier de plusieurs jours :
// pas de bande.
const MAX_MINUTES = 12 * 60
// Hors de cette fenêtre (réunion revue des jours plus tard, ouverte la
// veille), la bande n'a pas de sens.
const BEFORE_MINUTES = 60
const AFTER_MINUTES = 180
// Le dernier quart d'heure passe au jaune.
const LAST_MINUTES = 15

export const hourLabel = (date: Date): string => {
  const minutes = date.getMinutes()
  return minutes === 0 ? `${date.getHours()} h` : `${date.getHours()} h ${String(minutes).padStart(2, '0')}`
}

const clockLabel = (date: Date): string => `${date.getHours()} h ${String(date.getMinutes()).padStart(2, '0')}`

export const duration = (minutes: number): string =>
  minutes >= 60 ? `${Math.floor(minutes / 60)} h ${String(minutes % 60).padStart(2, '0')}` : `${minutes} min`

const plural = (count: number, word: string) => `${count} ${word}${count > 1 ? 's' : ''}`

export function meetingClock(
  now: Date,
  startsAt: string,
  endsAt: string,
  done: number,
  total: number,
): MeetingClock | null {
  const start = new Date(startsAt)
  const end = new Date(endsAt)
  const span = (end.getTime() - start.getTime()) / 60000
  if (!Number.isFinite(span) || span <= 0 || span > MAX_MINUTES) return null

  const elapsed = (now.getTime() - start.getTime()) / 60000
  // Arrondi à la minute entamée : « il reste 33 min » jusqu'à la fin de la 33e.
  const left = Math.ceil((end.getTime() - now.getTime()) / 60000)
  if (elapsed < -BEFORE_MINUTES || -left > AFTER_MINUTES) return null
  const share = Math.min(1, Math.max(0, elapsed / span))
  const endLabel = hourLabel(end)

  let phase: ClockPhase
  let text: string
  if (elapsed < 0) {
    phase = 'before'
    text = `on commence dans ${duration(Math.ceil(-elapsed))}`
  } else if (left < 0) {
    phase = 'over'
    text = `Dépassement : ${duration(-left)}`
  } else if (left <= LAST_MINUTES) {
    phase = 'last'
    text = left === 0 ? `C’est l’heure de finir` : `Plus que ${duration(left)}`
  } else {
    phase = 'running'
    text = `il reste ${duration(left)} · fin à ${endLabel}`
  }

  // Heures pleines strictement entre le début et la fin.
  const hours: { label: string; at: number }[] = []
  const tick = new Date(start)
  tick.setMinutes(0, 0, 0)
  tick.setHours(tick.getHours() + 1)
  while (tick < end) {
    hours.push({ label: `${tick.getHours()} h`, at: ((tick.getTime() - start.getTime()) / 60000 / span) * 100 })
    tick.setHours(tick.getHours() + 1)
  }

  // L'ordre du jour comparé à l'horloge, à un point près.
  let pace: MeetingClock['pace'] = null
  if (phase !== 'before' && total > 0 && done < total) {
    const gap = Math.round(done - share * total)
    pace = gap >= 0 ? { kind: 'ok', label: 'Dans les temps' } : { kind: 'late', label: `En retard de ${plural(-gap, 'point')}` }
  }

  let rhythm: MeetingClock['rhythm'] = null
  const remaining = total - done
  if (total > 0 && remaining === 0) rhythm = { kind: 'done', text: 'Tous les points sont traités' }
  else if (remaining > 0 && left <= 0)
    rhythm = { kind: 'over', text: `Heure de fin passée · ${plural(remaining, 'point')} à reporter ?` }
  else if (remaining > 0) {
    const per = Math.floor(Math.min(left, span) / remaining)
    rhythm =
      per < 5
        ? { kind: 'tight', text: `≈ ${per} min par point restant · pense à reporter` }
        : { kind: 'calm', text: `≈ ${per} min par point restant pour finir à ${endLabel}` }
  }

  return {
    phase,
    clock: clockLabel(now),
    text,
    pct: share * 100,
    agendaPct: total > 0 ? (done / total) * 100 : 0,
    hours,
    startLabel: hourLabel(start),
    endLabel,
    pace,
    rhythm,
  }
}
