// Adresse d'une page du catalogue avec ses paramètres (filtres, tri, page).
export function dsHref(slug: string, params: Record<string, string | number | string[] | undefined> = {}) {
  const search = new URLSearchParams()
  Object.entries(params).forEach(([key, value]) => {
    if (Array.isArray(value)) value.forEach((item) => search.append(`${key}[]`, item))
    else if (value !== undefined && value !== '' && value !== 1) search.set(key, String(value))
  })
  const query = search.toString()
  return `/design-system/${slug}${query ? `?${query}` : ''}`
}
