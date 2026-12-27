// La page d'un pôle : ses comptes d'abord, puis ses projets, qui en est, ce qu'il
// décide. Rendu par `TeamsController#show` (`Teams::PageProps`).
import { Head } from '@inertiajs/react'

import { AccountsBlock, Movements } from '../../components/teams/AccountsBlock'
import { ProjectsBlock } from '../../components/teams/ProjectsBlock'
import type { Accounts, Linked, Projects } from '../../components/teams/types'
import { Avatar, Badge, Button, Card, Empty, Facts, PageHeader, RichTextView, Row, Rows, type AvatarPerson } from '../../components/ui'

type Meeting = Linked & { id: number; moment: string }

export type Props = {
  team: { name: string; kind: string | null; analyticCode: string | null; parent: Linked | null; children: Linked[]; descriptionHtml: string | null }
  accounts: Accounts
  projects: Projects
  members: { id: number; person: AvatarPerson; url: string; referent: boolean }[]
  gatherings: { upcoming: Meeting[]; past: Meeting[] }
  decisions: { id: number; title: string; url: string; date: string | null; gathering: string | null }[]
  urls: { index: string; edit: string; newProject: string }
}

export default function Show({ team, accounts, projects, members, gatherings, decisions, urls }: Props) {
  const referents = members.filter(({ referent }) => referent).map(({ person }) => person.name)
  return (
    <>
      <Head title={team.name} />
      <PageHeader
        crumbs={[{ label: 'Pôles', href: urls.index }, { label: team.name }]}
        title={team.name}
        // Le classement des pôles appartient au collectif : tant qu'il n'a pas
        // tranché, on le dit.
        tags={<Badge tone={team.kind ? 'teal' : 'neutral'}>{team.kind ?? 'Pôle non classé'}</Badge>}
        phrase={referents.length > 0 ? `Porté par ${new Intl.ListFormat('fr').format(referents)}.` : 'Pas encore de référent·e.'}
        actions={
          <Button href={urls.edit}>
            Configurer ce pôle
          </Button>
        }
      />
      <div className="ui-team">
        <AccountsBlock accounts={accounts} />
        <ProjectsBlock projects={projects} newUrl={urls.newProject} />
        <div className="ui-set-split">
          <div className="ui-stack">
            <Card title="Rassemblements">
              {gatherings.upcoming.length + gatherings.past.length === 0 && <Empty>Aucun rassemblement rattaché à ce pôle.</Empty>}
              <Meetings title="À venir" meetings={gatherings.upcoming} />
              <Meetings title="Les derniers" meetings={gatherings.past} />
            </Card>
            <Card title="Décisions" sub="Prises lors de ces rassemblements.">
              {decisions.length === 0 ? (
                <Empty>Aucune décision enregistrée pour l’instant.</Empty>
              ) : (
                <Rows>
                  {decisions.map(({ id, title, url, date, gathering }) => (
                    <Row key={id} icon="check" title={title} href={url} sub={[[date, gathering].filter(Boolean).join(', ')]} />
                  ))}
                </Rows>
              )}
            </Card>
          </div>
          <div className="ui-stack">
            <Card title="Membres" badge={members.length || undefined}>
              {members.length === 0 ? (
                <Empty>Personne dans ce pôle pour l’instant.</Empty>
              ) : (
                <Rows>
                  {members.map(({ id, person, url, referent }) => (
                    <Row key={id} lead={<Avatar person={person} />} title={person.name} href={url} aside={referent && <Badge tone="teal">Référent·e</Badge>} />
                  ))}
                </Rows>
              )}
            </Card>
            <Card title="Le pôle">
              {team.descriptionHtml ? (
                <RichTextView html={team.descriptionHtml} />
              ) : (
                <p className="ui-body ui-muted">
                  Pas encore de description. <a href={urls.edit}>En écrire une</a>
                </p>
              )}
              <Facts
                missing="Aucun"
                items={[
                  { label: 'Code analytique', value: team.analyticCode },
                  ...(team.parent ? [{ label: 'Rattaché à', value: <a href={team.parent.url}>{team.parent.name}</a> }] : []),
                  ...(team.children.length > 0 ? [{ label: 'Regroupe', value: <Links items={team.children} /> }] : []),
                ]}
              />
            </Card>
          </div>
        </div>
        <Movements accounts={accounts} />
      </div>
    </>
  )
}

function Meetings({ title, meetings }: { title: string; meetings: Meeting[] }) {
  if (meetings.length === 0) return null
  return (
    <>
      <h3 className="ui-over">{title}</h3>
      <Rows>
        {meetings.map(({ id, name, url, moment }) => (
          <Row key={id} icon="calendar" title={name} href={url} sub={[moment]} />
        ))}
      </Rows>
    </>
  )
}

function Links({ items }: { items: Linked[] }) {
  return (
    <span className="ui-set-links">
      {items.map(({ name, url }) => (
        <a key={url} href={url}>
          {name}
        </a>
      ))}
    </span>
  )
}
