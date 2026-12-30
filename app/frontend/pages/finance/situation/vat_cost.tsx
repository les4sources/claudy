// CE QUE LA TVA COÛTE AUX 4 SOURCES (Michael, 2026-12-30) : la SRL facture à la
// Fondation, TVA comprise, le travail des personnes payées en reprise de compte
// gérant ; la Fondation ne récupère pas cette TVA. L'année, prestation par
// prestation, puis la règle sur un montant rond, puis les factures de la SRL.
// Rendu par `Finance::SituationController#vat_cost` (`Situation::VatCostProps`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { shareOf, plural } from '../../../components/reports/scale'
import { YearChoice, type YearProps } from '../../../components/reports/year'
import { FlowLegend, MoneyFlow, type Amounts } from '../../../components/situation/MoneyFlow'
import { Badge, Card, ChoiceField, Dialog, Disclosure, Empty, Money, PageHeader, Stat, Stats, Table } from '../../../components/ui'
import { formatEuros } from '../../../utils/money'

type Item = {
  key: string
  date: string
  label: string
  person: string
  throughCompany: boolean
  revenueCents: number
  costsCents: number
  feeCents: number
  vatCents: number
  afterCents: number
}
type Kind = Amounts & { key: string; label: string; text: string; count: number; unit: string; note: string | null; items: Item[] }
type Rule = Amounts & { key: string; label: string; basis: string; note: string | null }
type Invoice = { id: number; date: string; label: string; netCents: number; vatCents: number }
type InvoiceGroup = { netCents: number; vatCents: number; linkedVatCents: number; openVatCents: number; rows: Invoice[] }

export type Props = YearProps & {
  rate: number
  kinds: Kind[]
  totals: Amounts
  rules: Rule[]
  knownVatCents: number
  invoices: { totalVatCents: number; groups: { bakery: InvoiceGroup; activities: InvoiceGroup; others: InvoiceGroup } }
}

export default function VatCost({ year, previousYear, nextYear, rate, kinds, totals, rules, knownVatCents, invoices }: Props) {
  const [view, setView] = useState('with')
  const [opened, setOpened] = useState<Kind | null>(null)
  const withVat = view === 'with'
  const shown = kinds.filter((kind) => kind.count > 0)
  const max = Math.max(...shown.map((kind) => kind.revenueCents), 1)
  const { bakery, activities, others } = invoices.groups

  return (
    <>
      <Head title="Coût de la TVA" />
      <PageHeader
        over={`Situation financière · ${year}`}
        title="Ce que la TVA coûte aux 4 Sources"
        phrase={
          totals.vatCents > 0
            ? `Sur ${formatEuros(totals.beforeCents)} qui revenaient aux 4 Sources, la TVA en a pris ${formatEuros(totals.vatCents)}. Il reste ${formatEuros(totals.afterCents)}.`
            : `Aucune TVA de la SRL sur les activités de ${year}.`
        }
        actions={<YearChoice {...{ year, previousYear, nextYear }} />}
      />

      <p className="vc-why">
        Quand une personne est payée via la SRL, la SRL facture son travail à la Fondation avec {rate} % de TVA. La Fondation ne peut pas la récupérer : elle
        la paie sur sa propre part.
      </p>

      <div className="ui-stack">
        <Stats label={`L’année ${year}`}>
          <Stat label="Part des 4 Sources avant TVA" value={formatEuros(totals.beforeCents)} sub={`sur ${formatEuros(totals.revenueCents)} payés par les clients`} />
          <Stat label="Prise par la TVA" value={formatEuros(totals.vatCents)} sub={`${shareOf(totals.vatCents, totals.beforeCents)} de la part des 4 Sources`} />
          <Stat label="Ce qui reste" value={formatEuros(totals.afterCents)} sub={`${shareOf(totals.afterCents, totals.revenueCents)} de ce que paient les clients`} />
          <Stat
            label="Manque à gagner connu"
            value={formatEuros(knownVatCents)}
            sub="avec le pain et les activités facturées sans détail"
          />
        </Stats>

        <Card title="Où va l’argent des clients" sub="Les activités de l’année, toutes à la même échelle.">
          {shown.length === 0 ? (
            <Empty>Rien à montrer pour {year}.</Empty>
          ) : (
            <>
              <div className="vc-tools">
                <FlowLegend />
                <ChoiceField
                  label="Montrer"
                  value={view}
                  onChange={setView}
                  options={[
                    { value: 'with', label: 'Avec la TVA' },
                    { value: 'without', label: 'Sans la TVA' },
                  ]}
                />
              </div>
              <div className="vc-bars">
                {shown.map((kind) => (
                  <div className="vc-bar" key={kind.key}>
                    <div className="vc-bar-l">
                      <b>{kind.label}</b>
                      <small>{plural(kind.count, kind.unit)}</small>
                    </div>
                    <MoneyFlow label={kind.label} amounts={kind} withVat={withVat} max={max} />
                  </div>
                ))}
              </div>
              <Table
                caption="Où va l’argent des clients"
                rows={shown}
                rowKey={(kind) => kind.key}
                columns={[
                  {
                    key: 'label',
                    label: 'Activité',
                    mobile: 'title',
                    render: (kind) => (
                      <>
                        <button type="button" className="ui-card-link" onClick={() => setOpened(kind)}>
                          {kind.label}
                        </button>
                        {kind.note && <small className="vc-note">{kind.note}</small>}
                      </>
                    ),
                  },
                  { key: 'revenue', label: 'Payé par les clients', align: 'right', render: (kind) => <Money cents={kind.revenueCents} /> },
                  { key: 'costs', label: 'Frais', align: 'right', render: (kind) => <Money cents={kind.costsCents} /> },
                  { key: 'fee', label: 'Personnes', align: 'right', render: (kind) => <Money cents={kind.feeCents} /> },
                  { key: 'before', label: '4 Sources sans TVA', align: 'right', render: (kind) => <Money cents={kind.beforeCents} /> },
                  { key: 'vat', label: 'TVA', align: 'right', render: (kind) => <Money cents={kind.vatCents} /> },
                  { key: 'after', label: 'Il reste', align: 'right', render: (kind) => <Money cents={kind.afterCents} strong /> },
                ]}
                totals={{
                  label: 'Total',
                  values: {
                    revenue: <Money cents={totals.revenueCents} strong />,
                    costs: <Money cents={totals.costsCents} strong />,
                    fee: <Money cents={totals.feeCents} strong />,
                    before: <Money cents={totals.beforeCents} strong />,
                    vat: <Money cents={totals.vatCents} strong />,
                    after: <Money cents={totals.afterCents} strong />,
                  },
                }}
              />
            </>
          )}
        </Card>

        <Card title="La règle, sur un montant rond" sub="Ce que chaque façon de payer laisse aux 4 Sources, avec les tarifs d’aujourd’hui.">
          <FlowLegend />
          <div className="vc-bars">
            {rules.map((rule) => (
              <div className="vc-bar" key={rule.key}>
                <div className="vc-bar-l">
                  <b>{rule.label}</b>
                  <small>{rule.basis}</small>
                </div>
                <div>
                  <MoneyFlow label={rule.label} amounts={rule} withVat exact />
                  {(rule.vatCents > 0 || rule.note) && (
                    <p className="vc-bar-n">
                      {rule.vatCents > 0 && `La TVA prend ${shareOf(rule.vatCents, rule.beforeCents)} de la part des 4 Sources. `}
                      {rule.note}
                    </p>
                  )}
                </div>
              </div>
            ))}
          </div>
        </Card>

        <Card
          title="Ce que la SRL a facturé à la Fondation"
          sub={`${formatEuros(invoices.totalVatCents)} de TVA en ${year}, d’après ses factures.`}
        >
          <Table
            caption="TVA facturée par la SRL"
            rows={[
              { key: 'bakery', label: 'Production de pain', text: 'La vente du pain se compte dans Tranches de Vie : ici on voit la TVA payée, pas ce qui reste aux 4 Sources.', ...bakery },
              {
                key: 'activities',
                label: 'Activités facturées sans détail',
                text: `Le reste des factures d’activités, que Claudy ne relie à aucune prestation. ${formatEuros(activities.linkedVatCents)} de TVA de ces factures sont déjà comptés plus haut.`,
                ...activities,
              },
              { key: 'others', label: 'Autres factures', text: 'Fonctions support, informatique, conception : sans vente en face, elles ne sont pas dans le manque à gagner.', ...others },
            ]}
            rowKey={(group) => group.key}
            columns={[
              {
                key: 'label',
                label: 'Facturé pour',
                mobile: 'title',
                render: (group) => (
                  <>
                    <b>{group.label}</b>
                    <small className="vc-note">{group.text}</small>
                  </>
                ),
              },
              { key: 'count', label: 'Factures', align: 'right', render: (group) => group.rows.length },
              { key: 'vat', label: 'TVA', align: 'right', render: (group) => <Money cents={group.openVatCents} strong /> },
            ]}
          />
          <Disclosure summary="Voir les factures" count={bakery.rows.length + activities.rows.length + others.rows.length}>
            <Table
              caption="Factures de la SRL"
              rows={[...bakery.rows, ...activities.rows, ...others.rows]}
              rowKey={(invoice) => invoice.id}
              empty={<Empty>Aucune facture de la SRL en {year}.</Empty>}
              columns={[
                { key: 'date', label: 'Date', render: (invoice) => invoice.date },
                { key: 'label', label: 'Facture', mobile: 'title', render: (invoice) => invoice.label },
                { key: 'net', label: 'Hors TVA', align: 'right', render: (invoice) => <Money cents={invoice.netCents} /> },
                { key: 'vat', label: 'TVA', align: 'right', render: (invoice) => <Money cents={invoice.vatCents} /> },
              ]}
            />
          </Disclosure>
        </Card>

        <Disclosure summary="Comment c’est calculé">
          <ul className="vc-how">
            <li>La TVA se calcule sur ce que la SRL facture (la part de la personne), pas sur ce que paie le client.</li>
            <li>Passe par la SRL toute personne « payée via » une société sur sa fiche, ou dont le relevé est adressé à cette société.</li>
            <li>Une prestation compte à sa date, même si la SRL ne l’a pas encore facturée : c’est une TVA à venir.</li>
            <li>Les activités du catalogue sont comptées au tarif de leur fiche, même quand le séjour a un prix convenu ; un séjour offert compte pour 0 €.</li>
            <li>Pour une activité du catalogue, la SRL garde la différence entre ce qu’elle facture et ce qu’elle verse à la personne.</li>
          </ul>
        </Disclosure>
      </div>

      <Dialog open={opened !== null} onClose={() => setOpened(null)} wide over={String(year)} title={opened?.label ?? ''} dirty={false}>
        {opened && <Items kind={opened} />}
      </Dialog>
    </>
  )
}

function Items({ kind }: { kind: Kind }) {
  return (
    <>
      <p className="vc-why">{kind.text}</p>
      <Table
        caption={kind.label}
        rows={kind.items}
        rowKey={(item) => item.key}
        columns={[
          { key: 'date', label: 'Date', render: (item) => item.date },
          {
            key: 'label',
            label: 'Prestation',
            mobile: 'title',
            render: (item) => (
              <>
                {item.label}
                <small className="vc-note">
                  {item.person} {!item.throughCompany && <Badge>Sans la SRL</Badge>}
                </small>
              </>
            ),
          },
          { key: 'revenue', label: 'Client', align: 'right', render: (item) => <Money cents={item.revenueCents} /> },
          { key: 'costs', label: 'Frais', align: 'right', render: (item) => <Money cents={item.costsCents} /> },
          { key: 'fee', label: 'Personne', align: 'right', render: (item) => <Money cents={item.feeCents} /> },
          { key: 'vat', label: 'TVA', align: 'right', render: (item) => <Money cents={item.vatCents} /> },
          { key: 'after', label: 'Il reste', align: 'right', render: (item) => <Money cents={item.afterCents} strong /> },
        ]}
        totals={{
          label: 'Total',
          values: {
            revenue: <Money cents={kind.revenueCents} strong />,
            costs: <Money cents={kind.costsCents} strong />,
            fee: <Money cents={kind.feeCents} strong />,
            vat: <Money cents={kind.vatCents} strong />,
            after: <Money cents={kind.afterCents} strong />,
          },
        }}
      />
    </>
  )
}
