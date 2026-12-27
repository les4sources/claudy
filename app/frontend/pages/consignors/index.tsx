// Les artisans en dépôt-vente, et les carnets de l'épicerie. Rendu par
// `ConsignorsController#index` (`Settings::ConsignorProps`).
import { Link } from '@inertiajs/react'

import { RecordList, RecordName } from '../../components/settings/RecordList'
import { ActionButton, Badge, Button, Card, Status } from '../../components/ui'

type Consignor = {
  id: number
  name: string
  email: string | null
  settlement: string
  iban: string | null
  commission: string
  contract: string | null
  active: boolean
  portal: boolean
  urls: { edit: string; sheet: string; toggle: string }
}

export type Props = { consignors: Consignor[]; sheets: { label: string; url: string }[]; urls: { new: string; bank: string; checks: string } }

export default function Index({ consignors, sheets, urls }: Props) {
  return (
    <RecordList
      title="Dépôt-vente"
      phrase="Les artisans qui déposent leurs produits à l’épicerie. Chaque mois, on leur reverse leurs ventes, moins la commission."
      newLabel="Nouvel artisan"
      newUrl={urls.new}
      rows={consignors}
      empty="Aucun artisan en dépôt-vente pour l’instant."
      columns={[
        {
          key: 'name',
          label: 'Artisan',
          render: (consignor) => (
            <span className="ui-set-who">
              <RecordName name={consignor.name} url={consignor.urls.edit} />
              {consignor.email && <small>{consignor.email}</small>}
            </span>
          ),
        },
        {
          key: 'settlement',
          label: 'Règlement',
          render: ({ settlement, iban }) => (
            <span className="ui-set-who">
              {settlement}
              {iban && <small>{iban}</small>}
            </span>
          ),
        },
        { key: 'commission', label: 'Commission', align: 'right', mobile: 'aside', render: ({ commission }) => commission },
        { key: 'contract', label: 'Contrat', mobile: 'bare', render: ({ contract }) => contract ?? '—' },
        {
          key: 'status',
          label: 'Statut',
          mobile: 'bare',
          render: ({ active, portal }) => (
            <span className="ui-badges">
              <Status kind={active ? 'ok' : 'off'} label={active ? 'Actif' : 'Inactif'} />
              {portal && <Badge tone="teal">Espace artisan</Badge>}
            </span>
          ),
        },
        {
          key: 'actions',
          label: 'Gestes',
          align: 'right',
          actions: true,
          render: ({ name, active, urls: { sheet, toggle } }) => (
            <div className="ui-bk-gestures is-line">
              <Button small variant="ghost" href={sheet} external>
                Feuille
              </Button>
              <ActionButton
                small
                variant="ghost"
                href={toggle}
                method="patch"
                confirm={active ? { title: `Désactiver le contrat de ${name} ?`, text: 'Ses relevés passés restent.', confirmLabel: 'Désactiver' } : undefined}
              >
                {active ? 'Désactiver' : 'Réactiver'}
              </ActionButton>
            </div>
          ),
        },
      ]}
    >
      <Card title="Carnets de l’épicerie" sub="Leurs feuilles à imprimer, et le compte vers lequel pointent leurs QR.">
        <div className="ui-set-links">
          {sheets.map((sheet) => (
            <Button key={sheet.url} small href={sheet.url} external>
              {sheet.label}
            </Button>
          ))}
        </div>
        <div className="ui-set-links">
          <Link className="ui-btn ui-btn-s ui-btn-g" href={urls.checks}>
            Contrôle mensuel
          </Link>
          <Link className="ui-btn ui-btn-s ui-btn-g" href={urls.bank}>
            Coordonnées bancaires des QR
          </Link>
        </div>
      </Card>
    </RecordList>
  )
}
