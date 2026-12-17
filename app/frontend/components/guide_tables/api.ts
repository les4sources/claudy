// Les gestes de la grille partent en JSON vers `Guide::TablesController` et
// `Guide::TableRowsController`, avec le jeton CSRF du layout.
export class ApiError extends Error {}

function csrf(): string {
  return document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? ''
}

export async function api<T>(url: string, method: string, body?: unknown): Promise<T> {
  const isForm = body instanceof FormData
  const response = await fetch(url, {
    method,
    credentials: 'same-origin',
    headers: {
      Accept: 'application/json',
      'X-CSRF-Token': csrf(),
      ...(isForm || body === undefined ? {} : { 'Content-Type': 'application/json' }),
    },
    body: body === undefined ? undefined : isForm ? body : JSON.stringify(body),
  })
  if (response.status === 204) return undefined as T
  const data = await response.json().catch(() => ({}))
  if (!response.ok) {
    throw new ApiError(
      (data as { error?: string }).error ??
        (response.status === 403 ? 'Seuls les Sourciers modifient le Guide.' : 'Ça n’a pas marché, réessaie.'),
    )
  }
  return data as T
}
