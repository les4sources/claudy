export type StripDay = { busy: boolean; weekend: boolean }

// Un mois en bande : un trait par jour, plein quand le lieu est occupé, les
// week-ends libres un peu plus foncés.
export function DayStrip({ days }: { days: StripDay[] }) {
  const busy = days.filter((day) => day.busy).length
  return (
    <span className="rp-strip" role="img" aria-label={`${busy} jour${busy > 1 ? 's' : ''} sur ${days.length} occupé${busy > 1 ? 's' : ''}`}>
      {days.map((day, index) => (
        <i key={index} className={day.busy ? 'is-busy' : day.weekend ? 'is-weekend' : undefined} />
      ))}
    </span>
  )
}

export function StripKey() {
  return (
    <p className="rp-key">
      <span>
        <i className="is-busy" /> Occupé
      </span>
      <span>
        <i className="is-weekend" /> Week-end libre
      </span>
      <span>
        <i className="is-free" /> Semaine libre
      </span>
    </p>
  )
}
