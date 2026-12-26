// Tous les cycles, du plus récent au plus ancien. Rendu par `CyclesController#index`.
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import type { Cycle } from '../../components/cycles/types'
import { CycleTags } from '../../components/cycles/parts'
import { Button, Confirm, Empty, Menu, PageHeader, Table, type MenuItem } from '../../components/ui'
import { keep } from '../../utils/visits'

type Row = Cycle & { startDate: string; endDate: string; editUrl: string }

export type Props = { cycles: Row[]; urls: { home: string; new: string } }

export default function Index({ cycles, urls }: Props) {
  const [deleting, setDeleting] = useState<Row | null>(null)
  const items = (cycle: Row): MenuItem[] => [
    ...(cycle.closingUrl ? [{ label: 'Clôturer', icon: 'check' as const, href: cycle.closingUrl }] : []),
    { label: 'Modifier', icon: 'pencil', href: cycle.editUrl },
    { label: 'Supprimer', icon: 'trash', danger: true, onSelect: () => setDeleting(cycle) },
  ]
  return (
    <>
      <Head title="Tous les cycles" />
      <PageHeader
        crumbs={[{ label: 'Cycles', href: urls.home }, { label: 'Tous les cycles' }]}
        title="Tous les cycles"
        actions={
          <Button variant="primary" icon="plus" href={urls.new}>
            Nouveau cycle
          </Button>
        }
      />
      <section className="ui-card ui-list-card" aria-label="Les cycles">
        <Table
          caption="Les cycles"
          rows={cycles}
          rowKey={(cycle) => cycle.id}
          empty={<Empty title="Aucun cycle">Les actions vivent dans un cycle : crée le premier pour commencer.</Empty>}
          columns={[
            { key: 'name', label: 'Nom', render: (cycle) => <a href={cycle.url}>{cycle.name}</a> },
            { key: 'status', label: 'État', mobile: 'bare', render: (cycle) => <CycleTags cycle={cycle} /> },
            { key: 'start', label: 'Premier jour', render: (cycle) => cycle.startDate },
            { key: 'end', label: 'Dernier jour', render: (cycle) => cycle.endDate },
            { key: 'duration', label: 'Durée', render: (cycle) => cycle.duration },
            { key: 'actions', label: 'Gestes', actions: true, align: 'right', render: (cycle) => <Menu label={`Gestes pour « ${cycle.name} »`} items={items(cycle)} /> },
          ]}
        />
      </section>
      <Confirm
        open={deleting !== null}
        title="Supprimer ce cycle ?"
        confirmLabel="Supprimer"
        danger
        onCancel={() => setDeleting(null)}
        onConfirm={() => deleting && router.delete(deleting.url, { ...keep, onFinish: () => setDeleting(null) })}
      >
        Un cycle qui contient des actions ne se supprime pas.
      </Confirm>
    </>
  )
}
