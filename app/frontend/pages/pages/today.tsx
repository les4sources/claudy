// « AUJOURD'HUI » (Michael 2026-10-24) : la journée du domaine en une page, pour
// qui ouvre Claudy le matin. Une phrase, quatre chiffres, puis ce qui se passe
// dans l'ordre de l'horloge. Rendu par `PagesController#today`, données de
// `Today::PageProps`. AUCUN MONTANT ici (comptes partagés, tous rôles agenda).
import { Head } from '@inertiajs/react'

import { InstallInvite } from '../../components/today/InstallInvite'
import {
  ActionButton,
  Avatar,
  Button,
  Card,
  Empty,
  Icon,
  OPEN_STAY,
  PageHeader,
  Row,
  Rows,
  Stat,
  Stats,
  Status,
  StayModal,
  type AvatarPerson,
  type IconName,
  type StatusKind,
} from '../../components/ui'

type StatusProps = { kind: StatusKind; label: string } | null
type Figure = { value: number; sub: string }
type Role = { person: AvatarPerson; detail: string; phone: string | null }
type Line = { id: number; title: string; detail: string | null }

export type Props = {
  dateLabel: string
  phrase: string
  figures: { arrivals: Figure; departures: Figure; staying: Figure; dinner: Figure }
  entries: { time: string | null; kind: string; icon: IconName; title: string; detail: string | null; stayUrl: string | null; status: StatusProps }[]
  meals: { moment: string; title: string; detail: string; status: StatusProps }[]
  forMe: {
    kitchen: { id: number; title: string; detail: string; acceptUrl: string | null; refuseUrl: string | null }[]
    items: { icon: IconName; title: string; detail: string | null; href: string | null }[]
  } | null
  todos: { title: string; detail: string | null; href: string }[] | null
  roles: Record<'today' | 'yesterday' | 'tomorrow', Role[]>
  cycle: { week: { current: number; total: number } | null; actions: Line[]; delegated: Line[] } | null
  urls: {
    newExpenseReport: string | null
    newMissionReport: string | null
    agenda: string
    kitchen: string | null
    dashboard: string
    planning: string | null
    cycle: string | null
  }
}

export default function Today(props: Props) {
  const { figures, forMe, todos, cycle, urls } = props
  return (
    <StayModal>
      <Head title="Aujourd’hui" />
      <PageHeader
        over={props.dateLabel}
        title="Aujourd’hui"
        phrase={props.phrase}
        actions={
          <>
            {urls.newExpenseReport && (
              <Button icon="receipt" href={urls.newExpenseReport}>
                Note de frais
              </Button>
            )}
            {urls.newMissionReport && (
              <Button icon="map" href={urls.newMissionReport}>
                Note de mission
              </Button>
            )}
          </>
        }
      />
      <InstallInvite />
      <Stats label="La journée en chiffres">
        <Stat icon="in" label="Arrivées" {...figures.arrivals} />
        <Stat icon="out" label="Départs" {...figures.departures} />
        <Stat icon="moon" label="Sur place ce soir" {...figures.staying} />
        <Stat icon="utensils" label="Couverts ce soir" {...figures.dinner} />
      </Stats>

      <div className="ui-split">
        <div className="ui-stack">
          <Welcome entries={props.entries} agendaUrl={urls.agenda} />
          <Kitchen meals={props.meals} url={urls.kitchen} />
          {forMe && <ForMe forMe={forMe} dashboardUrl={urls.dashboard} />}
        </div>
        <div className="ui-stack">
          {todos && (
            <Card title="À traiter" waiting={todos.length}>
              {todos.length === 0 ? (
                <Empty>
                  <Status kind="ok" label="Rien en attente" />
                </Empty>
              ) : (
                <Rows>
                  {todos.map((todo) => (
                    <Row key={todo.title} whole href={todo.href} title={todo.title} sub={[todo.detail]} />
                  ))}
                </Rows>
              )}
            </Card>
          )}
          <Roles roles={props.roles} url={urls.planning} />
          {cycle && <MyCycle cycle={cycle} url={urls.cycle} />}
        </div>
      </div>
    </StayModal>
  )
}

function FootLink({ href, children }: { href: string | null; children: string }) {
  if (!href) return null
  return (
    <a className="ui-card-link ui-card-foot" href={href}>
      {children}
    </a>
  )
}

// Départs, arrivées, salles, événements, dans l'ordre de l'horloge. Un séjour
// s'ouvre dans la même modale que sur l'agenda.
function Welcome({ entries, agendaUrl }: { entries: Props['entries']; agendaUrl: string }) {
  return (
    <Card title="Accueil du jour">
      {entries.length === 0 ? (
        <Empty>Personne n’arrive ni ne part aujourd’hui. Les groupes déjà là restent sur l’agenda.</Empty>
      ) : (
        <Rows>
          {entries.map((entry, index) => (
            <Row
              key={entry.stayUrl ? `${entry.stayUrl}-${entry.kind}` : index}
              time={{ at: entry.time, note: entry.kind }}
              icon={entry.icon}
              title={entry.title}
              href={entry.stayUrl}
              link={OPEN_STAY}
              sub={[entry.detail]}
              status={entry.status && <Status {...entry.status} />}
            />
          ))}
        </Rows>
      )}
      <FootLink href={agendaUrl}>Ouvrir l’agenda</FootLink>
    </Card>
  )
}

function Kitchen({ meals, url }: { meals: Props['meals']; url: string | null }) {
  return (
    <Card title="Cuisine du jour">
      {meals.length === 0 ? (
        <Empty>Pas de repas commandé aujourd’hui.</Empty>
      ) : (
        <Rows>
          {meals.map((meal, index) => (
            <Row key={index} time={{ at: meal.moment }} icon="utensils" title={meal.title} sub={[meal.detail]} status={meal.status && <Status {...meal.status} />} />
          ))}
        </Rows>
      )}
      <FootLink href={url}>Ouvrir la cuisine</FootLink>
    </Card>
  )
}

// Ce qui attend SA réponse d'abord, puis ce que la personne porte.
function ForMe({ forMe, dashboardUrl }: { forMe: NonNullable<Props['forMe']>; dashboardUrl: string }) {
  return (
    <Card title="Pour toi" waiting={forMe.kitchen.length}>
      <Rows>
        {forMe.kitchen.map((meal) => (
          <Row
            key={meal.id}
            icon="utensils"
            title={meal.title}
            sub={[meal.detail]}
            aside={
              meal.acceptUrl &&
              meal.refuseUrl && (
                <span className="ui-row-act">
                  <ActionButton small href={meal.acceptUrl} method="patch">
                    Ok !
                  </ActionButton>
                  <Button small variant="ghost" href={meal.refuseUrl}>
                    Pas possible
                  </Button>
                </span>
              )
            }
          />
        ))}
        {forMe.items.map((item, index) => (
          <Row key={`${item.title}-${index}`} whole icon={item.icon} href={item.href} title={item.title} sub={[item.detail]} />
        ))}
      </Rows>
      <FootLink href={dashboardUrl}>Mon tableau de bord</FootLink>
    </Card>
  )
}

// Au poste aujourd'hui, puis en renfort ; dessous, qui veillait hier et qui
// veillera demain (Michael 2026-12-30).
function Roles({ roles, url }: { roles: Props['roles']; url: string | null }) {
  return (
    <Card title="Rôles du jour">
      {roles.today.length === 0 ? <Empty>Personne n’est inscrit aujourd’hui.</Empty> : <RoleRows roles={roles.today} />}
      {roles.yesterday.length > 0 && (
        <div className="ui-rows-sub">
          <h3 className="ui-over">Hier</h3>
          <RoleRows roles={roles.yesterday} />
        </div>
      )}
      {roles.tomorrow.length > 0 && (
        <div className="ui-rows-sub">
          <h3 className="ui-over">Demain</h3>
          <RoleRows roles={roles.tomorrow} />
        </div>
      )}
      <FootLink href={url}>Ouvrir le planning</FootLink>
    </Card>
  )
}

function RoleRows({ roles }: { roles: Role[] }) {
  return (
    <Rows>
      {roles.map((role, index) => (
        <Row
          key={`${role.person.name}-${index}`}
          lead={<Avatar person={role.person} />}
          title={role.person.name}
          sub={[role.detail]}
          aside={
            role.phone && (
              <a className="ui-ibtn ui-ibtn-o" href={`tel:${role.phone}`} aria-label={`Appeler ${role.person.name}`} title={`Appeler ${role.person.name}`}>
                <Icon name="phone" size={16} />
              </a>
            )
          }
        />
      ))}
    </Rows>
  )
}

function MyCycle({ cycle, url }: { cycle: NonNullable<Props['cycle']>; url: string | null }) {
  const { week } = cycle
  const label = week ? `semaine ${week.current} sur ${week.total}` : undefined
  return (
    <Card title="Mon cycle" sub={label}>
      {week && (
        <div className="ui-prog" role="img" aria-label={label}>
          {Array.from({ length: week.total }, (_, index) => (
            <i key={index} className={index + 1 < week.current ? 'd' : index + 1 === week.current ? 'n' : undefined} />
          ))}
        </div>
      )}
      {cycle.actions.length === 0 ? (
        <Empty>Aucune action en cours dans ce cycle.</Empty>
      ) : (
        <Rows>
          {cycle.actions.map((action) => (
            <Row key={action.id} title={action.title} sub={[action.detail]} />
          ))}
        </Rows>
      )}
      {cycle.delegated.length > 0 && (
        <div className="ui-rows-sub">
          <Rows>
            {cycle.delegated.map((action) => (
              <Row key={action.id} title={action.title} sub={[action.detail]} />
            ))}
          </Rows>
        </div>
      )}
      <FootLink href={url}>Ouvrir mon cycle</FootLink>
    </Card>
  )
}
