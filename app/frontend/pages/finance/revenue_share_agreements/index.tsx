// PARTAGES DE REVENUS : un hébergement partagé, un accord. Rendu par
// `Finance::RevenueShareAgreementsController#index`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Empty, PageHeader, Status, Table, type Column } from '../../../components/ui'

type Agreement = {
  id: number
  lodging: string
  beneficiary: string
  email: string | null
  iban: string | null
  sharePercent: number
  period: string
  active: boolean
  statements: number
  startsOn: string | null
  endsOn: string | null
  urls: { show: string; edit: string; toggle: string }
}

export type Props = { guide: GuideProps; agreements: Agreement[]; urls: { new: string } }

export default function Index({ guide, agreements, urls }: Props) {
  return (
    <>
      <Head title="Partages de revenus" />
      <PageHeader
        dense
        title="Partages de revenus"
        phrase="Un hébergement partagé, un accord : à qui, quelle part, à quel rythme."
        actions={
          <Link className="ui-btn ui-btn-p" href={urls.new}>
            Nouvel accord
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <section className="ui-card ui-list-card" aria-label="Les accords">
          <Table
            caption="Les accords de partage"
            rows={agreements}
            rowKey={(agreement) => agreement.id}
            columns={COLUMNS}
            empty={<Empty title="Aucun accord de partage">Crée le premier pour l’hébergement dont les recettes se partagent.</Empty>}
          />
        </section>
        <p className="ui-hint">Un relevé part du montant encodé sur la réservation, jamais recalculé. Un accord ne se supprime pas : désactivé, ses relevés restent lisibles.</p>
      </div>
    </>
  )
}

const COLUMNS: Column<Agreement>[] = [
  {
    key: 'lodging',
    label: 'Hébergement',
    render: ({ lodging, startsOn, endsOn, urls }) => (
      <>
        <Link className="ui-row-t" href={urls.show}>
          {lodging}
        </Link>
        <div className="ui-xp-sub">{[startsOn && `depuis le ${startsOn}`, endsOn && `jusqu’au ${endsOn}`].filter(Boolean).join(', ')}</div>
      </>
    ),
  },
  {
    key: 'beneficiary',
    label: 'Bénéficiaire',
    render: ({ beneficiary, email, iban }) => (
      <>
        {beneficiary}
        <div className="ui-xp-sub">{[email ?? 'Aucun email', iban].filter(Boolean).join(' · ')}</div>
      </>
    ),
  },
  { key: 'share', label: 'Part', align: 'right', render: (agreement) => `${agreement.sharePercent} %` },
  { key: 'period', label: 'Rythme', render: (agreement) => agreement.period },
  { key: 'statements', label: 'Relevés', align: 'right', render: (agreement) => agreement.statements },
  { key: 'active', label: 'Statut', mobile: 'bare', render: ({ active }) => <Status kind={active ? 'ok' : 'off'} label={active ? 'Actif' : 'Inactif'} /> },
  {
    key: 'actions',
    label: 'Gestes',
    align: 'right',
    actions: true,
    render: ({ active, beneficiary, urls }) => (
      <span className="ui-bk-gestures">
        <Link className="ui-btn ui-btn-s ui-btn-g" href={urls.edit}>
          Modifier
        </Link>
        <ActionButton
          small
          variant="ghost"
          method="patch"
          href={urls.toggle}
          confirm={active ? { title: `Désactiver l’accord de ${beneficiary} ?`, text: 'Tu pourras le réactiver.', confirmLabel: 'Désactiver' } : undefined}
        >
          {active ? 'Désactiver' : 'Réactiver'}
        </ActionButton>
      </span>
    ),
  },
]
