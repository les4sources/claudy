// Soumettre un vrai formulaire HTML, hors Inertia : pour un geste qui quitte
// l'écran React vers une page Slim (supprimer un rassemblement ramène à la
// liste). Le jeton CSRF vient de la balise `csrf-token` du layout.
export function submitNativeForm(url: string, method: 'post' | 'patch' | 'delete' = 'post') {
  const form = document.createElement('form')
  form.method = 'post'
  form.action = url
  const add = (name: string, value: string) => {
    const input = document.createElement('input')
    input.type = 'hidden'
    input.name = name
    input.value = value
    form.appendChild(input)
  }
  if (method !== 'post') add('_method', method)
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  if (token) add('authenticity_token', token)
  document.body.appendChild(form)
  form.submit()
}
