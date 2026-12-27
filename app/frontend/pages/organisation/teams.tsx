// L'annuaire des pôles, en cartes. Rendu par `OrganisationController#teams`
// (`Teams::DirectoryProps`).
import { Head } from '@inertiajs/react'

import { AvatarStack, Badge, Empty, Money, PageHeader, ProgressBar, Status } from '../../components/ui'
import type { TeamEntry } from '../teams/index'

type TeamCard = TeamEntry & { snapshot: { netCents: number; budgetPercent: number | null; toValidateCount: number } }

export default function Teams({ year, teams }: { year: number; teams: TeamCard[] }) {
  return (
    <>
      <Head title="Pôles" />
      <PageHeader title="Pôles" phrase="Leurs comptes, qui en est et ce qu’ils décident." />
      {teams.length === 0 ? (
        <Empty title="Aucun pôle pour l’instant">Un pôle se crée dans Paramètres › Pôles.</Empty>
      ) : (
        <div className="ui-pgrid ui-team-cards">
          {teams.map((team) => (
            <Tile key={team.id} team={team} year={year} />
          ))}
        </div>
      )}
    </>
  )
}

// Toute la carte mène au pôle (lien étiré sur le titre).
function Tile({ team, year }: { team: TeamCard; year: number }) {
  const { name, url, kind, parent, referents, people, snapshot } = team
  const { netCents, budgetPercent, toValidateCount } = snapshot
  return (
    <article className="ui-pcard">
      <h2 className="ui-pcard-t">
        <a className="ui-pcard-a" href={url}>
          {name}
        </a>
      </h2>
      <p className="ui-muted ui-small">
        {[parent && `Sous ${parent}`, referents.length > 0 ? `Porté par ${referents.join(', ')}` : 'Pas de référent·e'].filter(Boolean).join('. ')}
      </p>
      {(kind || toValidateCount > 0) && (
        <div className="ui-pcard-st">
          {kind && <Badge tone="teal">{kind}</Badge>}
          {toValidateCount > 0 && <Status kind="todo" label={`${toValidateCount} ${toValidateCount > 1 ? 'factures' : 'facture'} à valider`} />}
        </div>
      )}
      <div className="ui-team-snap">
        <p>
          <span className="ui-muted ui-small">Résultat {year}</span>
          <Money cents={netCents} signed strong whole />
        </p>
        {budgetPercent === null ? (
          <span className="ui-muted ui-small">Pas de budget {year}</span>
        ) : (
          <ProgressBar label="Charges prévues dépensées" value={budgetPercent} max={100} tone={budgetPercent > 100 ? 'red' : 'green'} text={`${budgetPercent} % des charges prévues`} />
        )}
      </div>
      <footer className="ui-pcard-f">{people.length > 0 ? <AvatarStack people={people} small /> : <span className="ui-muted ui-small">Personne pour l’instant</span>}</footer>
    </article>
  )
}
