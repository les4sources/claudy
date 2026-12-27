import { OBSERVATION_COLORS, OBSERVATION_GLYPHS } from '../../utils/map_realms'

type Realm = keyof typeof OBSERVATION_GLYPHS

// La feuille de la flore, la patte de la faune, le champignon de la fonge.
export function RealmIcon({ realm, label }: { realm: string; label: string }) {
  return (
    <span className="ui-mp-realm" style={{ color: OBSERVATION_COLORS[realm as Realm] ?? OBSERVATION_COLORS.flora }} role="img" aria-label={label} title={label}>
      <svg
        width="20"
        height="20"
        viewBox="0 0 24 24"
        fill="none"
        stroke="currentColor"
        strokeWidth={2}
        strokeLinecap="round"
        strokeLinejoin="round"
        aria-hidden="true"
        // Tracés constants de utils/map_realms.
        dangerouslySetInnerHTML={{ __html: OBSERVATION_GLYPHS[realm as Realm] ?? OBSERVATION_GLYPHS.flora }}
      />
    </span>
  )
}
