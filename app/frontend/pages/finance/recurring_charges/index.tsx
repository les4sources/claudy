// CHARGES RÉCURRENTES : ce qui se facture chaque mois aux habitants. Rien ne se
// génère tout seul : on choisit un mois, on relit l'aperçu, on confirme. Rendu
// par `Finance::RecurringChargesController#index`.
import { Head, Link } from '@inertiajs/react'
import { useState } from 'react'

import { Button, Empty, Money, PageHeader, SearchableSelect, Status, Table, type SelectOption } from '../../../components/ui'

type Charge = {
  id: number
  label: string
  active: boolean
  basis: string
  split: string | null
  rateKey: string | null
  target: string | null
  targetCount: number | null
  amountCents: number | null
  period: string
  url: string
}

export type Props = { charges: Charge[]; month: string; months: SelectOption[]; urls: { new: string; preview: string } }

export default function Index({ charges, month, months, urls }: Props) {
  const [chosen, setChosen] = useState(month)
  return (
    <>
      <Head title="Charges récurrentes" />
      <PageHeader
        title="Charges récurrentes"
        phrase="Posées une fois, générées chaque mois."
        actions={
          <Button icon="plus" href={urls.new}>
            Nouvelle charge
          </Button>
        }
      />
      <div className="ui-stack">
        <section className="ui-card ui-ma-card ui-rc-month" aria-labelledby="generer">
          <div>
            <h2 id="generer">Générer un mois</h2>
            <p>L’aperçu montre chaque écriture avant de l’écrire.</p>
          </div>
          <SearchableSelect label="Mois" hideLabel options={months} value={chosen} placeholder="Chercher un mois…" onChange={setChosen} />
          <Link className="ui-btn ui-btn-p" href={urls.preview} data={{ month: chosen }}>
            Voir l’aperçu
          </Link>
        </section>
        <section className="ui-card ui-list-card" aria-label="Les charges">
          <Table
            caption="Les charges récurrentes"
            rows={charges}
            rowKey={(charge) => charge.id}
            empty={<Empty title="Aucune charge récurrente">La cagnotte, les forfaits dôme et la pension d’un animal se posent ici une fois, puis se génèrent chaque mois.</Empty>}
            columns={[
              {
                key: 'label',
                label: 'Libellé',
                render: (charge) => (
                  <>
                    <Link className="ui-row-t" href={charge.url}>
                      {charge.label}
                    </Link>
                    {charge.split && <small className="ui-xp-sub">Scindée : {charge.split}</small>}
                    {!charge.active && (
                      <div>
                        <Status kind="off" label="Inactive" />
                      </div>
                    )}
                  </>
                ),
              },
              {
                key: 'target',
                label: 'Pour',
                render: (charge) => (
                  <>
                    {charge.target}
                    {charge.targetCount !== null && (
                      <small className="ui-xp-sub">
                        {charge.targetCount} compte{charge.targetCount > 1 ? 's' : ''}
                      </small>
                    )}
                  </>
                ),
              },
              { key: 'basis', label: 'Base', render: (charge) => charge.basis },
              { key: 'period', label: 'Période', mobile: 'hide', render: (charge) => <span className="ui-small">{charge.period}</span> },
              {
                key: 'amount',
                label: 'Montant unitaire',
                align: 'right',
                mobile: 'aside',
                render: (charge) => (charge.amountCents === null ? <Status kind="todo" label="Tarif introuvable" /> : <Money cents={charge.amountCents} strong />),
              },
            ]}
          />
        </section>
      </div>
    </>
  )
}
