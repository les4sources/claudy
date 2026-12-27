import { plantColor, STRATUM_GLYPHS } from '../../utils/map_strata'
import type { PlantRef } from './types'

const DEFAULT_GLYPH = '<circle cx="12" cy="12" r="4"/>'

// La vignette d'une plante : sa première photo, sinon le pictogramme de sa
// strate sur la couleur de sa santé, comme son marqueur sur la carte.
export function PlantThumb({ plant }: { plant: Pick<PlantRef, 'thumbUrl' | 'stratum' | 'health' | 'dead'> }) {
  if (plant.thumbUrl) return <img className="ui-mp-thumb" src={plant.thumbUrl} alt="" loading="lazy" />
  const glyph = STRATUM_GLYPHS[plant.stratum ?? ''] ?? DEFAULT_GLYPH
  return (
    <span className="ui-mp-thumb" style={{ background: plantColor(plant) }} aria-hidden="true">
      <svg
        width="20"
        height="20"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth={1.75}
        strokeLinecap="round"
        strokeLinejoin="round"
        // Tracés constants de utils/map_strata, jamais une donnée du serveur.
        dangerouslySetInnerHTML={{ __html: glyph }}
      />
    </span>
  )
}
