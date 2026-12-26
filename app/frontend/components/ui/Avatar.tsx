// Avatar rond du design system v2 (`ui_avatar` côté Ruby) : la photo de la
// personne, sinon ses initiales sur une teinte calculée côté serveur.
export type AvatarPerson = {
  name: string
  initials: string
  tone: string
  photoUrl: string | null
}

export function Avatar({ person, small = false }: { person: AvatarPerson; small?: boolean }) {
  const classes = `ui-av${small ? ' ui-av-s' : ''}`
  if (person.photoUrl) {
    return <img className={`${classes} ui-av-photo`} src={person.photoUrl} alt="" aria-hidden="true" />
  }
  return (
    <span className={`${classes} ui-av-${person.tone}`} aria-hidden="true">
      {person.initials}
    </span>
  )
}

// Pile d'avatars qui se chevauchent, noms lus par les lecteurs d'écran.
export function AvatarStack({ people, small = false }: { people: AvatarPerson[]; small?: boolean }) {
  if (people.length === 0) return null
  return (
    <span className={`ui-avs${small ? ' ui-avs-s' : ''}`}>
      {people.map((person, index) => (
        <Avatar key={index} person={person} small={small} />
      ))}
      <span className="ui-sr">{people.map((person) => person.name).join(', ')}</span>
    </span>
  )
}
