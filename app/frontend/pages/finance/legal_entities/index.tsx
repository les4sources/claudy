// Les entités juridiques et ce que chacune porte. Rendu par
// `Finance::LegalEntitiesController#index` (`Settings::LegalEntityProps`).
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Badge, PageHeader, Table } from '../../../components/ui'

export type Props = {
  guide: GuideProps
  entities: {
    id: number
    name: string
    active: boolean
    form: string
    vatRegime: string
    vatNumber: string | null
    fiscalYears: number
    cashAccounts: number
    entries: number
    urls: { edit: string; destroy: string; fiscalYears: string; cashAccounts: string }
  }[]
  newUrl: string
}

export default function Index({ guide, entities, newUrl }: Props) {
  return (
    <>
      <Head title="Entités juridiques" />
      <PageHeader
        title="Entités juridiques"
        phrase="Les structures qui tiennent chacune leur comptabilité."
        actions={
          <Link className="ui-btn ui-btn-p" href={newUrl}>
            Nouvelle entité
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <section className="ui-card ui-list-card" aria-label="Les entités">
          <Table
            caption="Les entités juridiques"
            rows={entities}
            rowKey={(entity) => entity.id}
            columns={[
              {
                key: 'name',
                label: 'Entité',
                render: ({ name, active, urls }) => (
                  <span className="ui-set-name">
                    <Link href={urls.edit}>{name}</Link>
                    {!active && <Badge>Inactive</Badge>}
                  </span>
                ),
              },
              { key: 'form', label: 'Forme', mobile: 'bare', render: ({ form }) => form },
              {
                key: 'vat',
                label: 'Régime TVA',
                render: ({ vatRegime, vatNumber }) => (
                  <span className="ui-set-who">
                    {vatRegime}
                    {vatNumber && <small>{vatNumber}</small>}
                  </span>
                ),
              },
              { key: 'fiscalYears', label: 'Exercices', align: 'right', render: ({ fiscalYears, urls }) => <a href={urls.fiscalYears}>{fiscalYears}</a> },
              { key: 'cashAccounts', label: 'Comptes de trésorerie', align: 'right', render: ({ cashAccounts, urls }) => <a href={urls.cashAccounts}>{cashAccounts}</a> },
              { key: 'entries', label: 'Écritures', align: 'right', render: ({ entries }) => entries },
              {
                key: 'actions',
                label: 'Gestes',
                align: 'right',
                actions: true,
                render: ({ name, urls }) => (
                  <ActionButton
                    small
                    icon="trash"
                    iconOnly
                    href={urls.destroy}
                    method="delete"
                    confirm={{ title: `Supprimer l’entité « ${name} » ?`, text: 'Elle ne doit porter ni exercice, ni compte, ni écriture.', confirmLabel: 'Supprimer', danger: true }}
                  >
                    {`Supprimer ${name}`}
                  </ActionButton>
                ),
              },
            ]}
          />
        </section>
      </div>
    </>
  )
}
