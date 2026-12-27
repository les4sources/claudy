import { router } from '@inertiajs/react'
import { useState } from 'react'

import { keep } from '../../utils/visits'
import { Avatar, Card, Empty, type AvatarPerson } from '../ui'

export type RoleState = 'backup' | 'selected' | null
export type DayRole = { id: number; name: string; people: { id: number; person: AvatarPerson; state: RoleState; phone: boolean }[] }

const STATES = { backup: 'en renfort', selected: 'au poste' } as const

// Qui tient quel rôle ce jour-là. Un clic fait avancer la personne d'un cran :
// personne, en renfort, au poste, puis de nouveau personne.
export function Roles({ roles, date, editable, url }: { roles: DayRole[]; date: string; editable: boolean; url: string }) {
  const [busy, setBusy] = useState(false)
  const turn = (roleId: number, humanId: number) => {
    if (busy) return
    setBusy(true)
    router.post(url, { role_id: roleId, human_id: humanId, date }, { ...keep, onFinish: () => setBusy(false) })
  }

  return (
    <Card title="Rôles du jour" sub={editable ? 'Un clic : en renfort. Un deuxième : au poste. Un troisième : libre.' : undefined}>
      {roles.length === 0 && <Empty>Aucun rôle n’est défini.</Empty>}
      {roles.map((role) => (
        <div className="ui-dy-role" key={role.id}>
          <h3 className="ui-label">{role.name}</h3>
          {role.people.length === 0 && <Empty>Personne dans cette équipe.</Empty>}
          <div className="ui-dy-people">
            {role.people.map(({ id, person, state, phone }) => {
              const detail = [state && STATES[state], phone && 'ligne de garde'].filter(Boolean).join(', ')
              const body = (
                <>
                  <Avatar person={person} small />
                  <span>
                    {person.name}
                    {detail && <small>{detail}</small>}
                  </span>
                </>
              )
              const className = `ui-dy-who${state ? ` is-${state}` : ''}`
              return editable ? (
                <button type="button" key={id} className={className} aria-label={`${person.name}, ${role.name} : ${detail || 'libre'}`} onClick={() => turn(role.id, id)}>
                  {body}
                </button>
              ) : (
                <span key={id} className={className}>
                  {body}
                </span>
              )
            })}
          </div>
        </div>
      ))}
    </Card>
  )
}
