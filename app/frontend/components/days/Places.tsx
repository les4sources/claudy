import type { StatusOf } from '../stays/types'
import { OPEN_STAY, Status } from '../ui'

export type Use = { name: string; detail: string | null; stay: boolean; url: string | null; payment: StatusOf | null }
export type Place = { id: number; name: string; detail: string | null; photoUrl: string | null; taken: Use[] }

// Les chambres (avec leur photo) ou les espaces du jour : qui les occupe, ou
// « Libre ». Un nom ouvre le séjour en panneau.
export function Places({ places }: { places: Place[] }) {
  return (
    <ul className="ui-dy-places">
      {places.map((place) => (
        <li key={place.id} className={place.taken.length > 0 ? 'is-taken' : undefined}>
          {place.photoUrl && <img src={place.photoUrl} alt="" width={48} height={48} loading="lazy" />}
          <div>
            <p className="ui-dy-n">
              {place.name}
              {place.detail && <small>{place.detail}</small>}
            </p>
            {place.taken.length === 0 && <p className="ui-dy-free">Libre</p>}
            {place.taken.map((use, index) => (
              <div className="ui-dy-use" key={index}>
                {use.url ? (
                  <a href={use.url} {...(use.stay ? OPEN_STAY : {})}>
                    {use.name}
                  </a>
                ) : (
                  <b>{use.name}</b>
                )}
                {use.detail && <small>{use.detail}</small>}
                {use.payment && <Status {...use.payment} />}
              </div>
            ))}
          </div>
        </li>
      ))}
    </ul>
  )
}
