// La fiche d'un client : ses séjours, ses coordonnées, ce qu'on lui a écrit.
// On coche des séjours pour les fusionner ou les donner à un autre client.
// Rendu par `CustomersController#show` (`Customers::PageProps`).
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import { ReassignDialog } from '../../components/customers/ReassignDialog'
import { SentEmailDialog, type SentEmail } from '../../components/customers/SentEmailDialog'
import { mergeLabel } from '../../components/stays/StayMerge'
import { StayMergeDialog, type MergeUrls } from '../../components/stays/StayMergeDialog'
import type { StatusOf } from '../../components/stays/types'
import {
  ActionButton,
  Button,
  Card,
  Empty,
  Facts,
  Money,
  Notice,
  OPEN_STAY,
  PageHeader,
  PLATFORMS,
  RichTextView,
  Row,
  Rows,
  SelectionBar,
  Status,
  StayModal,
  type Fact,
  type Platform,
  type SelectOption,
} from '../../components/ui'
import { keep } from '../../utils/visits'
import type { Customer } from './index'

type Stay = {
  id: number
  url: string
  dates: string
  contact: string
  platform: Platform | null
  category: string | null
  composition: string[]
  totalCents: number
  status: StatusOf
  payment: StatusOf | null
}

export type Props = {
  customer: Customer & {
    phone: string | null
    organizationName: string | null
    vatNumber: string | null
    language: string
    internal: boolean
    notesHtml: string | null
  }
  upcoming: Stay[]
  past: Stay[]
  emails: { id: number; subject: string; sentOn: string; issue: string | null }[]
  email: SentEmail | null
  deletionBlocker: string | null
  targets?: SelectOption[]
  urls: { index: string; show: string; edit: string; merge: string; reassign: string; stayMerge: MergeUrls }
}

export default function Show({ customer, upcoming, past, emails, email, deletionBlocker, targets, urls }: Props) {
  const [picked, setPicked] = useState<number[]>([])
  const [asking, setAsking] = useState<'merge' | 'reassign' | null>(null)
  const stays = [...upcoming, ...past]
  // Un séjour parti ailleurs entre-temps ne reste pas coché.
  const chosen = stays.filter((stay) => picked.includes(stay.id))
  const ids = chosen.map((stay) => stay.id)
  const toggle = (id: number) => setPicked((all) => (all.includes(id) ? all.filter((one) => one !== id) : [...all, id]))
  const done = () => {
    setAsking(null)
    setPicked([])
  }
  const showEmail = (id: number | null) => router.get(urls.show, id ? { email: id } : {}, { ...keep, only: ['email'], replace: true })

  const facts: (Fact | false)[] = [
    { label: 'Type', value: customer.type },
    customer.internal && { label: 'Client interne', value: 'Ses séjours ne comptent ni comme arrivées ni comme départs.' },
    { label: 'Email', value: customer.email && <a href={`mailto:${customer.email}`}>{customer.email}</a> },
    { label: 'Téléphone', value: customer.phone && <a href={`tel:${customer.phone}`}>{customer.phone}</a> },
    customer.organizationName !== null && { label: 'Organisation', value: customer.organizationName },
    customer.vatNumber !== null && { label: 'Numéro de TVA', value: customer.vatNumber },
    { label: 'Langue', value: customer.language },
  ]

  const list = (title: string, rows: Stay[], none: string) => (
    <Card title={title} badge={rows.length || undefined}>
      {rows.length === 0 && <Empty>{none}</Empty>}
      <Rows>
        {rows.map((stay) => (
          <StayRow key={stay.id} stay={stay} checked={ids.includes(stay.id)} onToggle={() => toggle(stay.id)} />
        ))}
      </Rows>
    </Card>
  )

  return (
    <StayModal>
      <Head title={customer.name} />
      <PageHeader
        crumbs={[{ label: 'Clients', href: urls.index }, { label: customer.name }]}
        title={customer.name}
        phrase={stays.length === 0 ? 'Aucun séjour.' : `${stays.length} séjour${stays.length > 1 ? 's' : ''}, dont ${upcoming.length} à venir.`}
        actions={
          <>
            <Button icon="swap" href={urls.merge}>
              Fusionner ce client
            </Button>
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
            {deletionBlocker === null && (
              <ActionButton
                variant="ghost"
                icon="trash"
                href={urls.show}
                method="delete"
                confirm={{ title: `Supprimer ${customer.name} ?`, text: 'Ce client n’a aucun séjour ; il quitte la liste.', confirmLabel: 'Supprimer le client', danger: true }}
              >
                Supprimer
              </ActionButton>
            )}
          </>
        }
      />
      <div className="ui-stack">
        {customer.catchAll && (
          <Notice tone="todo" title="Client fourre-tout">
            Coche ses séjours pour les assigner à leurs vrais clients.
          </Notice>
        )}
        <div className="ui-xp-cols">
          <div className="ui-stack">
            {list('Séjours à venir', upcoming, 'Aucun séjour à venir.')}
            {list('Séjours passés', past, 'Aucun séjour passé.')}
          </div>
          <div className="ui-stack">
            <Card title="Coordonnées">
              <Facts items={facts.filter((fact): fact is Fact => fact !== false)} />
              {deletionBlocker !== null && <small className="ui-xp-sub">Suppression impossible : {deletionBlocker}.</small>}
            </Card>
            {customer.notesHtml && (
              <Card title="Notes internes">
                <RichTextView html={customer.notesHtml} />
              </Card>
            )}
            <Card title="Emails envoyés" badge={emails.length || undefined}>
              {emails.length === 0 && <Empty>Aucun email envoyé à ce client.</Empty>}
              <Rows>
                {emails.map((sent) => (
                  <Row
                    key={sent.id}
                    title={sent.subject}
                    href={`${urls.show}?email=${sent.id}`}
                    link={{
                      onClick: (event) => {
                        event.preventDefault()
                        showEmail(sent.id)
                      },
                    }}
                    sub={[sent.sentOn]}
                    status={sent.issue && <Status kind="no" label={sent.issue} />}
                  />
                ))}
              </Rows>
            </Card>
          </div>
        </div>
      </div>
      <SelectionBar items={chosen.map((stay) => ({ id: stay.id, label: stay.dates }))} onRemove={(id) => toggle(Number(id))} onClear={() => setPicked([])}>
        <Button small variant="primary" onClick={() => setAsking('reassign')}>
          Assigner à un autre client
        </Button>
        {stays.length > 1 && (
          <Button small disabled={ids.length < 2} onClick={() => setAsking('merge')}>
            {mergeLabel(ids.length)}
          </Button>
        )}
      </SelectionBar>
      <ReassignDialog url={urls.reassign} stayIds={ids} targets={targets} open={asking === 'reassign'} onClose={() => setAsking(null)} onDone={done} />
      <StayMergeDialog urls={urls.stayMerge} stayIds={ids} returnUrl={urls.show} open={asking === 'merge'} onClose={() => setAsking(null)} onMerged={done} />
      <SentEmailDialog email={email} onClose={() => showEmail(null)} />
    </StayModal>
  )
}

function StayRow({ stay, checked, onToggle }: { stay: Stay; checked: boolean; onToggle: () => void }) {
  return (
    <Row
      lead={
        <label className="ui-cu-pick">
          <input type="checkbox" checked={checked} onChange={onToggle} aria-label={`Choisir le séjour du ${stay.dates}`} />
        </label>
      }
      title={stay.dates}
      href={stay.url}
      link={OPEN_STAY}
      sub={[
        [stay.contact, stay.platform && PLATFORMS[stay.platform], stay.category].filter((text) => text && text !== '—').join(' · '),
        stay.composition.join(', '),
      ]}
      status={
        <span className="ui-cu-st">
          <Status {...stay.status} />
          {stay.payment && <Status {...stay.payment} />}
        </span>
      }
      aside={
        <b>
          <Money cents={stay.totalCents} />
        </b>
      }
    />
  )
}
