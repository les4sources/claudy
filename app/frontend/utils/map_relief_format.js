// Les mesures de la vue 3D, écrites en clair : lues par le moteur et par l'écran.

export function formatHours(hours) {
  const total = Math.round(hours * 4) * 15
  const h = Math.floor(total / 60)
  const m = total % 60
  return m ? `${h} h ${String(m).padStart(2, '0')}` : `${h} h`
}

export function formatNumber(value, digits = 0) {
  return Number(value).toLocaleString('fr-BE', { minimumFractionDigits: digits, maximumFractionDigits: digits })
}

export function formatVolume(m3) {
  if (m3 < 10) return `${formatNumber(m3, 1)} m³`
  return `${formatNumber(m3)} m³`
}

export function formatDepth(meters) {
  if (meters < 0.01) return `${formatNumber(meters * 1000)} mm`
  if (meters < 1) return `${formatNumber(meters * 100)} cm`
  return `${formatNumber(meters, 2)} m`
}

export function formatArea(m2) {
  if (m2 < 10000) return `${formatNumber(m2)} m²`
  return `${formatNumber(m2 / 10000, 1)} ha`
}

export function formatDuration(seconds) {
  const total = Math.floor(seconds)
  const h = Math.floor(total / 3600)
  const m = Math.floor((total % 3600) / 60)
  const s = total % 60
  return h > 0 ? `${h} h ${String(m).padStart(2, '0')}` : `${m} min ${String(s).padStart(2, '0')}`
}

export function formatMinutes(minutes) {
  return minutes >= 60 ? `${formatNumber(minutes / 60)} h` : `${minutes} min`
}

// Des minutes depuis minuit : « 14h05 ».
export function formatHour(minutes) {
  return `${Math.floor(minutes / 60)}h${String(minutes % 60).padStart(2, '0')}`
}
