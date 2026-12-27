// Paramètres › Accès : ce que chaque compte peut ouvrir dans Claudy, et ce que
// chaque rôle lit du Guide. Rendu par `AccessRolesController#index`
// (`Settings::AccessRoleProps`).
import { Head } from '@inertiajs/react'

import { RoleMatrix, type MatrixRow } from '../../components/settings/RoleMatrix'
import { Badge, Card, Empty, Facts, PageHeader } from '../../components/ui'

type Role = { value: string; label: string }

export type Props = {
  roles: (Role & { description: string })[]
  users: (MatrixRow & { email: string | null; note: string | null })[]
  readerRoles: Role[]
  chapters: MatrixRow[]
  urls: { users: string; chapters: string }
}

export default function Index({ roles, users, readerRoles, chapters, urls }: Props) {
  return (
    <>
      <Head title="Accès" />
      <PageHeader title="Accès" phrase="Ce que chaque compte peut ouvrir dans Claudy." />
      <div className="ui-stack">
        <Card title="Les rôles" sub="Un compte peut en avoir plusieurs, leurs droits s’additionnent. Sans rôle, il ne voit rien.">
          <Facts items={roles.map((role) => ({ label: role.label, value: role.description }))} />
        </Card>
        <Card title="Les comptes" badge={users.length}>
          <RoleMatrix
            label="Les rôles de chaque compte"
            corner="Compte"
            rows={users}
            roles={roles}
            param="users"
            url={urls.users}
            submitLabel="Enregistrer les accès"
            cellLabel={(user, role) => `${role.label} pour ${user.name}`}
            describe={(user) => (
              <span className="ui-set-who">
                {user.name}
                {user.email && <small>{user.email}</small>}
                {user.note && <Badge tone="yellow">{user.note}</Badge>}
              </span>
            )}
          />
        </Card>
        <div id="guide">
          <Card title="Le Guide, par rôle" sub="Les sections que lit chaque rôle. Les Sourciers lisent tout et sont les seuls à écrire ; un compte restreint à ses activités lit celles des porteur·euses.">
            {chapters.length === 0 ? (
              <Empty>Le Guide n’a encore aucune section.</Empty>
            ) : (
              <RoleMatrix
                label="Les sections du Guide que lit chaque rôle"
                corner="Section"
                rows={chapters}
                roles={readerRoles}
                param="chapters"
                url={urls.chapters}
                submitLabel="Enregistrer les sections"
                cellLabel={(chapter, role) => `${role.label} lit « ${chapter.name} »`}
                describe={(chapter) => chapter.name}
              />
            )}
          </Card>
        </div>
      </div>
    </>
  )
}
