import { MonthCalendar } from '../../ui'
import { CALENDAR_TODAY, EVENTS } from '../fixtures'
import { dsHref } from '../href'
import { Rules, Specimen } from '../Specimen'
import type { DsProps } from '../types'

export function CalendarDemo({ props }: { props: DsProps }) {
  const { mois, jour } = props.query
  const href = (month: string, day?: string) => dsHref('calendrier', { mois: month, jour: day })
  return (
    <>
      <Specimen
        title="Un mois"
        note="Le mois et le jour choisis sont dans l’adresse. Clique un jour : sa liste s’ouvre sous la grille. Au clavier : flèches, Début, Fin, et Page haut ou Page bas pour changer de mois. L’exemple est figé au 14 janvier 2027 ; février n’a presque rien, mai est vide."
        code={'<MonthCalendar month="2027-01" day={day} today={today} events={events} hrefFor={(month, day) => …} />'}
      >
        <MonthCalendar month={mois || '2027-01'} day={jour || undefined} today={CALENDAR_TODAY} events={EVENTS} hrefFor={href} />
      </Specimen>
      <Specimen title="À l’étroit" note="Sous 560 px, dans une colonne ou sur téléphone, les rubans deviennent des traits et la liste du jour dit tout. C’est la place du bloc qui compte, pas celle de l’écran.">
        <div className="ds-narrow">
          <MonthCalendar month={mois || '2027-01'} day={jour || undefined} today={CALENDAR_TODAY} events={EVENTS} hrefFor={href} />
        </div>
      </Specimen>
      <Rules
        dos={[
          'Une nuitée porte `overnight` : un départ et une arrivée le même jour tiennent côte à côte.',
          'La teinte et le pictogramme disent de quoi on parle ; la forme du ruban dit l’état.',
          'Rails envoie tout ce qui touche les semaines affichées, jours voisins compris.',
        ]}
        donts={['Le jaune plein pour autre chose que « ça attend » (`todo`).', 'Un calendrier pour trois dates : des lignes (Rows) suffisent.', 'Y mettre les annulés d’office : ils cachent ce qui a vraiment lieu.']}
      />
    </>
  )
}
