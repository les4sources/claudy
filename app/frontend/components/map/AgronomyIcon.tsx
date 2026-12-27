import { AGRONOMY_COLORS, AGRONOMY_TRIANGLE, PENDING_COLOR } from '../../utils/map_agronomy'

const PENDING = '<circle cx="12" cy="12" r="8.5" stroke-dasharray="3 2.5" fill="none"/><path d="M12 8.5v4M12 15.5h.01"/>'

// L'état du sol lu dans les plantes : un triangle à sa couleur, ou un cercle
// pointillé tant que le relevé attend son analyse. Le mot est toujours à côté.
export function AgronomyIcon({ agronomy, size = 18 }: { agronomy: string | null; size?: number }) {
  const color = AGRONOMY_COLORS[agronomy ?? '']
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      style={{ flex: 'none', color: color ?? PENDING_COLOR }}
      stroke="currentColor"
      strokeWidth={2}
      strokeLinecap="round"
      aria-hidden="true"
      // Tracés constants, jamais une donnée du serveur.
      dangerouslySetInnerHTML={{ __html: color ? AGRONOMY_TRIANGLE : PENDING }}
    />
  )
}
