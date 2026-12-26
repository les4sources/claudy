import { useState } from 'react'

import { ActiveFilters, ChipFilter, Empty, FilterBar, Money, Row, Rows, SearchFilter, Segmented, Status, Thread, type Comment } from '../../ui'
import { fold } from '../../../utils/fold'
import { sendVisit } from '../../../utils/visits'
import { COMMENTS, PEOPLE, STAY_STATUS, STAY_TYPES, STAYS, type StayRow } from '../fixtures'
import { dsHref } from '../href'
import { Rules, Specimen } from '../Specimen'
import type { DsProps } from '../types'

const TYPE_KEYS = Object.keys(STAY_TYPES) as StayRow['type'][]

export function FiltersDemo({ props }: { props: DsProps }) {
  const { q, statut, types } = props.query
  const base = { q, statut, types }
  const matches = STAYS.filter(
    (stay) =>
      (!q || fold(stay.name).includes(fold(q))) &&
      (!statut || stay.status === statut) &&
      (types.length === 0 || types.includes(stay.type)),
  )
  const toggled = (type: string) => (types.includes(type) ? types.filter((t) => t !== type) : [...types, type])
  const active = [
    ...(q ? [{ label: `« ${q} »`, removeHref: dsHref('filtres', { ...base, q: '' }) }] : []),
    ...(statut ? [{ label: STAY_STATUS[statut as StayRow['status']] ?? statut, removeHref: dsHref('filtres', { ...base, statut: '' }) }] : []),
    ...types.map((type) => ({ label: STAY_TYPES[type as StayRow['type']] ?? type, removeHref: dsHref('filtres', { ...base, types: toggled(type) }) })),
  ]
  return (
    <>
      <Specimen
        title="Barre de filtres"
        note="Recherche (sans casse ni accents), un statut (un seul choix : pastilles), des types (plusieurs choix : cases). Tout est dans l’adresse : copie-la, elle garde la liste filtrée."
        code={'<FilterBar><SearchFilter value={q} /><Segmented … /><ChipFilter … /></FilterBar><ActiveFilters … />'}
      >
        <FilterBar>
          <SearchFilter value={q} placeholder="Chercher un séjour…" />
          <Segmented
            label="Statut"
            items={[
              { label: 'Tous', href: dsHref('filtres', { ...base, statut: '' }), current: !statut },
              ...(['wait', 'pre', 'ok'] as const).map((kind) => ({
                label: STAY_STATUS[kind],
                href: dsHref('filtres', { ...base, statut: kind }),
                current: statut === kind,
                count: STAYS.filter((stay) => stay.status === kind).length,
              })),
            ]}
          />
          <ChipFilter label="Type" chips={TYPE_KEYS.map((type) => ({ label: STAY_TYPES[type], href: dsHref('filtres', { ...base, types: toggled(type) }), on: types.includes(type) }))} />
        </FilterBar>
        <ActiveFilters filters={active} clearHref={dsHref('filtres')} count={`${matches.length} séjour${matches.length > 1 ? 's' : ''}`} />
        {matches.length === 0 ? (
          <Empty title="Aucun séjour ne correspond" action={<a className="ui-card-link" href={dsHref('filtres')}>Effacer les filtres</a>}>
            Essaie un autre mot, ou retire un filtre.
          </Empty>
        ) : (
          <Rows>
            {matches.slice(0, 8).map((stay) => (
              <Row
                key={stay.id}
                icon="calendar"
                title={stay.name}
                sub={[`${stay.arrivalLabel} · ${STAY_TYPES[stay.type]}`]}
                status={<Status kind={stay.status} label={STAY_STATUS[stay.status]} />}
                aside={<Money cents={stay.totalCents} />}
              />
            ))}
          </Rows>
        )}
      </Specimen>
      <Specimen
        title="Pastilles basses"
        note="Pour une longue rangée dans un en-tête : le saut de mois de l’agenda. `title` précise au survol ce que l’étiquette abrège."
        code={'<Segmented dense label="Aller au mois" items={mois} />'}
      >
        <Segmented
          dense
          label="Aller au mois"
          items={['Novembre', 'Décembre', 'Janvier'].map((month, index) => ({ label: `${month.slice(0, 3)}.`, title: month, href: `${dsHref('filtres', base)}#${month}`, current: index === 1 }))}
        />
      </Specimen>
      <Rules
        dos={['Un seul choix : pastilles (Segmented). Plusieurs : cases (ChipFilter).', 'La structure (Fondation, SRL…) se choisit toujours en pastilles.', 'Les filtres actifs restent visibles, chacun avec sa croix.']}
        donts={['Un bouton « Filtrer » : la liste se met à jour seule.', 'Une liste déroulante pour choisir une structure.']}
      />
    </>
  )
}

export function ThreadDemo({ props }: { props: DsProps }) {
  const [comments, setComments] = useState<Comment[]>(COMMENTS)
  const send = (html: string) =>
    sendVisit('post', props.urls.geste, { back: 'discussion', label: 'Message envoyé', kind: 'info' }, {
      onSuccess: () => setComments((list) => [...list, { id: Date.now(), author: PEOPLE[2], at: 'à l’instant', html, mine: true, editable: true }]),
    })
  const gesture = (label: string, onSuccess: () => void) => sendVisit('post', props.urls.geste, { back: 'discussion', label, kind: 'info' }, { onSuccess })
  const edit = (comment: Comment, html: string) =>
    gesture('Message corrigé', () => setComments((list) => list.map((c) => (c.id === comment.id ? { ...c, html } : c))))
  const remove = (comment: Comment) => gesture('Message supprimé', () => setComments((list) => list.filter((c) => c.id !== comment.id)))
  return (
    <>
      <Specimen title="Fil de discussion" note="Du plus ancien au plus récent ; tes messages en jaune. Écris-en un : il passe par Rails, qui répond comme un vrai écran. Si l’envoi échoue, le message reste dans la zone. Les tiens se corrigent et se suppriment." code={"<Thread comments={comments} onSend={(html) => sendVisit('post', url, { html })} onEdit={…} onDelete={…} />"}>
        <Thread comments={comments} onSend={send} onEdit={edit} onDelete={remove} />
      </Specimen>
      <Specimen title="Sans message, lecture seule">
        <Thread comments={[]} />
      </Specimen>
    </>
  )
}
