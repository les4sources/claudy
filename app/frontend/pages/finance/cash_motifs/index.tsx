// LES MOTIFS DE CAISSE : le vocabulaire de la feuille d'espèces, et le compte
// auquel chacun affecte. Rendu par `Finance::CashMotifsController#index`.
import { Head, Link } from '@inertiajs/react'

import { OrderButtons } from '../../../components/finance/OrderButtons'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Code, Empty, Notice, PageHeader, Status, Table, type Column } from '../../../components/ui'

type Motif = {
  id: number
  label: string
  position: number
  directionLabel: string
  generalAccount: string
  teamName: string | null
  entityName: string
  active: boolean
  urls: { edit: string; move: string; toggle: string }
}

export type Props = { guide: GuideProps; motifs: Motif[]; urls: { new: string } }

export default function Index({ guide, motifs, urls }: Props) {
  return (
    <>
      <Head title="Motifs de caisse" />
      <PageHeader
        dense
        title="Motifs de caisse"
        phrase="Choisir un motif suffit à ranger une ligne de caisse."
        actions={
          <Link className="ui-btn" href={urls.new}>
            Nouveau motif
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Notice title="Le motif est l’affectation">
          Il porte le compte général, le pôle et la structure. Le modifier ne change jamais une ligne déjà saisie : elle a gardé sa propre copie.
        </Notice>
        {motifs.length === 0 ? (
          <Empty title="Aucun motif pour l’instant">
            Crée le premier, ou lance <Code>rake finance:seed_cash_motifs</Code> pour poser le vocabulaire de la feuille de caisse (Bar, Épicerie, Dépôt en banque…).
          </Empty>
        ) : (
          <section className="ui-card ui-list-card" aria-label="Les motifs">
            <Table caption="Les motifs de caisse, dans l’ordre de la liste de saisie" columns={columns(motifs)} rows={motifs} rowKey={(motif) => motif.id} />
          </section>
        )}
      </div>
    </>
  )
}

const columns = (motifs: Motif[]): Column<Motif>[] => [
  {
    key: 'label',
    label: 'Motif',
    render: (motif) => (
      <>
        <Link className="ui-row-t" href={motif.urls.edit}>
          {motif.label}
        </Link>
        {!motif.active && <Status kind="off" label="Inactif" />}
      </>
    ),
  },
  { key: 'direction', label: 'Sens', render: (motif) => motif.directionLabel },
  {
    key: 'account',
    label: 'Affectation',
    render: (motif) => (
      <>
        {motif.generalAccount}
        <span className="ui-bk-under">{[motif.teamName ?? 'Aucun pôle', motif.entityName].join(' · ')}</span>
      </>
    ),
  },
  {
    key: 'order',
    label: 'Ordre',
    render: (motif) => (
      <OrderButtons name={motif.label} href={motif.urls.move} first={motif.id === motifs[0].id} last={motif.id === motifs[motifs.length - 1].id} />
    ),
  },
  {
    key: 'actions',
    label: 'Actions',
    align: 'right',
    actions: true,
    render: (motif) =>
      motif.active ? (
        <ActionButton
          small
          variant="ghost"
          method="patch"
          href={motif.urls.toggle}
          confirm={{ title: `Désactiver « ${motif.label} » ?`, text: 'Il ne sera plus proposé à la saisie. Les lignes déjà notées le gardent.', confirmLabel: 'Désactiver' }}
        >
          Désactiver
        </ActionButton>
      ) : (
        <ActionButton small variant="ghost" method="patch" href={motif.urls.toggle}>
          Réactiver
        </ActionButton>
      ),
  },
]
