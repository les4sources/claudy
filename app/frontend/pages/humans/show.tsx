// La fiche d'un membre : ses coordonnées, son compte d'accès, ses pôles. Rendu par
// `HumansController#show` (`Settings::HumanProps`).
import { Head, Link } from '@inertiajs/react'

import { ActionButton, Badge, Button, Card, Empty, Facts, PageHeader, RichTextView, Row, Rows, Status } from '../../components/ui'
import type { TeamOf } from './index'

export type Props = {
  human: {
    name: string
    active: boolean
    photoUrl: string | null
    email: string | null
    phone: string | null
    summary: string | null
    iban: string | null
    descriptionHtml: string | null
    accountEmail: string | null
  }
  teams: TeamOf[]
  urls: { index: string; edit: string; destroy: string; createAccount: string; resendInvitation: string; access: string; editTeams: string }
}

export default function Show({ human, teams, urls }: Props) {
  return (
    <>
      <Head title={human.name} />
      <PageHeader
        crumbs={[{ label: 'Équipe', href: urls.index }, { label: human.name }]}
        title={human.name}
        phrase={human.summary}
        tags={<Status kind={human.active ? 'ok' : 'off'} label={human.active ? 'Actif' : 'Inactif'} />}
        actions={
          <>
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.destroy}
              method="delete"
              confirm={{ title: `Supprimer ${human.name} de l’équipe ?`, text: 'Pour garder sa fiche sans lui laisser d’accès, passe-la plutôt en inactif.', confirmLabel: 'Supprimer de l’équipe', danger: true }}
            >
              Supprimer
            </ActionButton>
            <Link className="ui-btn ui-btn-p" href={urls.edit}>
              Modifier
            </Link>
          </>
        }
      />
      <div className="ui-set-split">
        <div className="ui-stack">
          <Card title="Informations">
            <Facts
              items={[
                { label: 'Email', value: human.email && <a href={`mailto:${human.email}`}>{human.email}</a> },
                { label: 'Téléphone', value: human.phone && <a href={`tel:${human.phone}`}>{human.phone}</a> },
                { label: 'IBAN', value: human.iban ?? 'Pas d’IBAN : une note de frais ne pourra pas lui être virée.' },
              ]}
            />
          </Card>
          {human.descriptionHtml && (
            <Card title="Présentation">
              <RichTextView html={human.descriptionHtml} />
            </Card>
          )}
          <Card title="Pôles">
            {teams.length === 0 ? (
              <Empty>{human.name} n’appartient à aucun pôle pour l’instant.</Empty>
            ) : (
              <Rows>
                {teams.map((team) => (
                  <Row
                    key={team.id}
                    icon="users"
                    title={team.name}
                    href={team.url}
                    sub={[team.kind]}
                    aside={<Badge tone={team.referent ? 'teal' : 'neutral'}>{team.role}</Badge>}
                  />
                ))}
              </Rows>
            )}
            <div className="ui-set-after">
              <Button small href={urls.editTeams}>
                Modifier ses pôles
              </Button>
            </div>
          </Card>
        </div>
        <div className="ui-stack">
          {human.photoUrl && <img className="ui-set-photo" src={human.photoUrl} alt={`Photo de ${human.name}`} />}
          <Card title="Compte d’accès">
            {human.accountEmail ? (
              <div className="ui-stack">
                <p className="ui-body">
                  Se connecte à Claudy avec <strong>{human.accountEmail}</strong>. Ce que son compte ouvre se règle dans <a href={urls.access}>Accès</a>.
                </p>
                <ActionButton small href={urls.resendInvitation}>
                  Renvoyer l’invitation
                </ActionButton>
              </div>
            ) : human.email ? (
              <div className="ui-stack">
                <p className="ui-body">Pas encore de compte. Crée-le pour que {human.name} puisse se connecter et gérer ses activités.</p>
                <ActionButton small variant="primary" href={urls.createAccount}>
                  Créer un compte d’accès
                </ActionButton>
              </div>
            ) : (
              <p className="ui-body">Ajoute d’abord une adresse email à sa fiche pour pouvoir lui créer un compte d’accès.</p>
            )}
          </Card>
        </div>
      </div>
    </>
  )
}
