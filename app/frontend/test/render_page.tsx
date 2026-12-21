// Rend un écran Inertia dans jsdom, comme le ferait le navigateur : un objet
// `page` (composant + props + données partagées) passé à <App>.
import { App } from '@inertiajs/react'
import { render } from '@testing-library/react'
import type { ComponentType } from 'react'

export function renderPage<P extends Record<string, unknown>>(
  component: ComponentType<P>,
  props: P,
  shared: Record<string, unknown> = { currentUser: { name: 'Malau Test', firstName: 'Malau' } },
  flash: Record<string, string> = {},
) {
  const initialPage = {
    component: 'test/page',
    props: { errors: {}, ...shared, ...props },
    url: '/test',
    version: null,
    clearHistory: false,
    encryptHistory: false,
    flash,
  }
  return render(
    <App
      initialPage={initialPage as never}
      initialComponent={component as never}
      resolveComponent={() => component as never}
    />,
  )
}
