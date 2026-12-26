// Une pastille de COULEUR devant un nom : le type d'un rassemblement, une
// catégorie de l'agenda. Toujours suivie du mot : la couleur ne dit rien seule.
export function Dot({ color }: { color: string }) {
  return <i className="ui-dot" style={{ background: color }} aria-hidden="true" />
}
