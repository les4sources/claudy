// Les horaires habituels d'un type de rassemblement (« 09:00 », 360 minutes),
// en champs de formulaire. La fin peut tomber un autre jour. Sans heure
// habituelle, rien ne change.
type Usual = { startsAt: string | null; minutes: number | null }

const two = (number: number) => String(number).padStart(2, '0')

export function usualTimes({ startsAt, minutes }: Usual, date: string) {
  if (!startsAt) return {}
  const [hour, minute] = startsAt.split(':').map(Number)
  const total = hour * 60 + minute + (minutes ?? 60)
  const endsAtTime = `${two(Math.floor(total / 60) % 24)}:${two(total % 60)}`
  if (!date) return { startsAtTime: startsAt, endsAtTime }
  const end = new Date(`${date}T00:00:00Z`)
  end.setUTCDate(end.getUTCDate() + Math.floor(total / (24 * 60)))
  return { startsAtTime: startsAt, endsAtTime, endsAtDate: end.toISOString().slice(0, 10) }
}
