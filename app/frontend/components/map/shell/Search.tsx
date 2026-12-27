import type { LayerKind } from '../../../utils/map_engine'
import { Disclosure, IconButton, SearchableSelect } from '../../ui'
import type { MapView, Props } from './types'

// Ce que chaque mode cherche, les mêmes champs que `Maps::Search`.
const PLACEHOLDERS: Partial<Record<LayerKind, string>> = {
  management: 'Nom, consigne, tâche…',
  plants: 'Nom, espèce, numéro…',
  network: 'Nœud, type, consigne…',
  comments: 'Dans les commentaires…',
  biodiversity: 'Une espèce observée…',
  venues: 'Gîte, salle, client du jour…',
  welcome: 'Nom, description…',
}

// « 3 / 12 » quand on parcourt, sinon ce qu'on a trouvé.
export function resultsLabel(count: number, index: number) {
  if (index >= 0) return `${index + 1} / ${count}`
  if (count === 0) return 'Aucun résultat'
  return count === 1 ? '1 résultat' : `${count} résultats`
}

// La recherche cherche dans la couche choisie, et elle seule. Entrée va au
// premier résultat, ↑ ↓ passent de l'un à l'autre, Échap efface.
export function Search({ state, act, plantFilters }: MapView & { plantFilters: Props['plantFilters'] }) {
  const { search, activeKind } = state
  if (!search.supported || !activeKind) return null
  const filled = Object.values(search.filters).filter(Boolean).length
  const browsing = search.active && search.count > 0

  return (
    <div className="ui-map-search">
      <div className="ui-map-search-f">
        <input
          type="search"
          className="ui-input"
          value={search.query}
          placeholder={PLACEHOLDERS[activeKind]}
          aria-label="Chercher dans la couche choisie"
          autoComplete="off"
          autoCorrect="off"
          autoCapitalize="off"
          spellCheck={false}
          onChange={(event) => act((map) => map.search.setQuery(event.target.value))}
          onKeyDown={(event) => act((map) => map.search.keydown(event))}
        />
        {(search.query || filled > 0) && <IconButton small icon="x" label="Effacer la recherche" onClick={() => act((map) => map.search.clear())} />}
      </div>
      {(search.active || search.pending) && (
        <div className="ui-map-found">
          <span aria-live="polite">{search.pending ? 'Recherche…' : resultsLabel(search.count, search.index)}</span>
          {browsing && (
            <>
              <IconButton small outlined icon="left" label="Résultat précédent" onClick={() => act((map) => map.search.step(-1))} />
              <IconButton small outlined icon="right" label="Résultat suivant" onClick={() => act((map) => map.search.step(1))} />
            </>
          )}
        </div>
      )}
      {activeKind === 'plants' && (
        <Disclosure summary="Filtrer les plantes" count={filled || undefined}>
          <div className="ui-map-filters">
            {plantFilters.map((filter) => (
              <SearchableSelect
                key={filter.name}
                label={filter.label}
                options={filter.options}
                value={search.filters[filter.name] ?? ''}
                placeholder="Tout"
                clearable
                onChange={(value) => act((map) => map.search.setFilter(filter.name, value))}
              />
            ))}
          </div>
        </Disclosure>
      )}
    </div>
  )
}
