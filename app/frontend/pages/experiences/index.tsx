// Les activités : les créneaux du mois, puis la liste.
// Rendu par `ExperiencesController#index` (`Experiences::IndexProps`).
import { Head } from '@inertiajs/react'

import { DaysHead, dayClass, MonthNav, type Month } from '../../components/experiences/months'
import { Button, Empty, Money, PageHeader, Table } from '../../components/ui'

type Experience = {
  id: number
  name: string
  url: string
  photoUrl: string | null
  upcomingSlots: number
  carriers: string | null
  fixedPriceCents: number | null
  priceCents: number | null
  minimumPriceCents: number | null
  participants: string
  duration: string | null
}

export type Props = {
  calendar: Month & { rows: { id: number; name: string; url: string; counts: (number | null)[] }[] }
  experiences: Experience[]
  newUrl: string | null
}

export default function Index({ calendar, experiences, newUrl }: Props) {
  return (
    <>
      <Head title="Activités" />
      <PageHeader
        title="Activités"
        phrase="Ce qu’on propose, qui le porte et quand."
        actions={
          newUrl && (
            <Button variant="primary" icon="plus" href={newUrl}>
              Nouvelle activité
            </Button>
          )
        }
      />
      <div className="ui-stack">
        <section className="ui-card" aria-labelledby="creneaux">
          <div className="ui-card-h ui-xp-h">
            <h2 className="ui-h3" id="creneaux">
              Créneaux du mois
            </h2>
            <MonthNav month={calendar} />
          </div>
          {calendar.rows.length === 0 ? (
            <div className="ui-card-b">
              <Empty>Aucun créneau posé ce mois-ci. Ils se posent depuis la fiche de chaque activité.</Empty>
            </div>
          ) : (
            <div className="ui-xp-grid is-flush" role="region" aria-label="Créneaux du mois" tabIndex={0}>
              <table>
                <DaysHead days={calendar.days} corner="Activité" />
                <tbody>
                  {calendar.rows.map((row) => (
                    <tr key={row.id}>
                      <th scope="row">
                        <a href={row.url}>{row.name}</a>
                      </th>
                      {row.counts.map((count, index) => {
                        const day = calendar.days[index]
                        return (
                          <td key={day.date} className={dayClass(day)}>
                            {count && (
                              <span className="ui-xp-n" title={`${count} créneau${count > 1 ? 'x' : ''} le ${day.label}`}>
                                {count}
                              </span>
                            )}
                          </td>
                        )
                      })}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>

        <section className="ui-card ui-list-card" aria-label="Les activités">
          <Table
            caption="Les activités"
            rows={experiences}
            rowKey={(experience) => experience.id}
            empty={<Empty title="Aucune activité">Ajoute la première pour pouvoir la proposer pendant un séjour.</Empty>}
            columns={[
              { key: 'name', label: 'Activité', render: (experience) => <Name experience={experience} /> },
              { key: 'carriers', label: 'Porteur·euse', render: (experience) => experience.carriers ?? '—' },
              { key: 'fixed', label: 'Forfait', align: 'right', render: (experience) => <Price cents={experience.fixedPriceCents} /> },
              {
                key: 'price',
                label: 'Par personne',
                align: 'right',
                render: (experience) => (
                  <>
                    <Price cents={experience.priceCents} />
                    {experience.minimumPriceCents && (
                      <small className="ui-xp-sub">
                        minimum <Money cents={experience.minimumPriceCents} />
                      </small>
                    )}
                  </>
                ),
              },
              { key: 'participants', label: 'Groupe', render: (experience) => experience.participants, mobile: 'bare' },
              { key: 'duration', label: 'Durée', render: (experience) => experience.duration ?? '—' },
            ]}
          />
        </section>
      </div>
    </>
  )
}

function Name({ experience: { name, url, photoUrl, upcomingSlots } }: { experience: Experience }) {
  return (
    <span className="ui-xp-name">
      {photoUrl ? <img src={photoUrl} alt="" loading="lazy" /> : <span className="ui-xp-nophoto" aria-hidden="true" />}
      <span>
        <a href={url}>{name}</a>
        <small className="ui-xp-sub">{upcomingSlots === 0 ? 'aucun créneau à venir' : `${upcomingSlots} créneau${upcomingSlots > 1 ? 'x' : ''} à venir`}</small>
      </span>
    </span>
  )
}

const Price = ({ cents }: { cents: number | null }) => (cents ? <Money cents={cents} /> : <>—</>)
