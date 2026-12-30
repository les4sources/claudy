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
type Source = { key: string; label: string; note: string | null; vatCents: number; invoicedCents: number; upcomingCents: number }
type Lead = { key: string; label: string; text: string; check: string; gainCents: number }
type Invoice = { id: number; date: string; label: string; netCents: number; vatCents: number }
type InvoiceGroup = { netCents: number; vatCents: number; linkedVatCents: number; openVatCents: number; rows: Invoice[] }

export type Props = YearProps & {
  rate: number
  kinds: Kind[]
  totals: Amounts
  rules: Rule[]
  sources: { rows: Source[]; vatCents: number; invoicedCents: number; upcomingCents: number }
  leads: Lead[]
  invoices: { totalVatCents: number; lastDate: string | null; groups: { bakery: InvoiceGroup; activities: InvoiceGroup; others: InvoiceGroup } }
}

export default function VatCost({ year, previousYear, nextYear, rate, kinds, totals, rules, sources, leads, invoices }: Props) {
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
          sources.vatCents > 0
            ? `En ${year}, la TVA coûte ${formatEuros(sources.vatCents)} aux 4 Sources sur leurs activités, le pain et les repas.`
            : `Aucune TVA de la SRL sur les activités de ${year}.`
        }
        actions={<YearChoice {...{ year, previousYear, nextYear }} />}
      />

      <p className="vc-why">
        Certaines personnes sont payées via la SRL. La SRL facture alors leur travail à la Fondation avec {rate} % de TVA, qu’elle reverse à l’État. Les
        activités de la Fondation sont exemptées de TVA : elle ne peut donc pas récupérer celle qu’elle paie. Elle la prend sur sa propre part.
      </p>

      <div className="ui-stack">
        <Stats label={`L’année ${year}`}>
          <Stat
            label="TVA sur les activités"
            value={formatEuros(sources.vatCents)}
            sub={`${formatEuros(sources.invoicedCents)} déjà facturés, ${formatEuros(sources.upcomingCents)} à venir`}
          />
          <Stat label="TVA sur le fonctionnement" value={formatEuros(others.vatCents)} sub="fonctions support, informatique, conception" />
          <Stat label="TVA en tout" value={formatEuros(sources.vatCents + others.vatCents)} sub="aucune n’est récupérée par la Fondation" />
        </Stats>

        <Card title="La TVA, activité par activité" sub={`Ce qui compose les ${formatEuros(sources.vatCents)} de ${year}.`}>
          <Table
            caption="Coût de la TVA par activité"
            rows={sources.rows}
            rowKey={(source) => source.key}
            empty={<Empty>Aucune TVA en {year}.</Empty>}
            columns={[
              {
                key: 'label',
                label: 'Activité',
                mobile: 'title',
                render: (source) => (
                  <>
                    <b>{source.label}</b>
                    {source.note && <small className="vc-note">{source.note}</small>}
                  </>
                ),
              },
              { key: 'invoiced', label: 'Déjà facturé', align: 'right', render: (source) => <Money cents={source.invoicedCents} /> },
              { key: 'upcoming', label: 'À venir', align: 'right', render: (source) => <Money cents={source.upcomingCents} /> },
              { key: 'vat', label: 'TVA', align: 'right', render: (source) => <Money cents={source.vatCents} strong /> },
            ]}
            totals={{
              label: 'Total',
              values: {
                invoiced: <Money cents={sources.invoicedCents} strong />,
                upcoming: <Money cents={sources.upcomingCents} strong />,
                vat: <Money cents={sources.vatCents} strong />,
              },
            }}
          />
          <p className="vc-aside">
            <b>Déjà facturé</b> : la SRL a envoyé sa facture. <b>À venir</b> : le travail est fait, la facture n’est pas encore reçue ou pas encore reliée.
            {others.vatCents > 0 && ` La TVA sur le fonctionnement (${formatEuros(others.vatCents)}) n’est pas dans ce tableau : aucune activité vendue ne lui correspond.`}
          </p>
        </Card>

        <Card title="Qui reçoit quoi" sub="La règle, sur un montant rond, avec les tarifs d’aujourd’hui.">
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

        <Card title="Où va l’argent des clients" sub={`Les activités dont on connaît les ventes, sans le pain : sur ${formatEuros(totals.beforeCents)} de part des 4 Sources, la TVA prend ${formatEuros(totals.vatCents)}. Il reste ${formatEuros(totals.afterCents)}.`}>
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
                  { key: 'fee', label: 'Rémunération', align: 'right', render: (kind) => <Money cents={kind.feeCents} /> },
                  { key: 'before', label: 'Part avant TVA', align: 'right', render: (kind) => <Money cents={kind.beforeCents} /> },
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

        <Card
          title="Ce que la SRL a facturé à la Fondation"
          sub={`Ses factures de ${year}${invoices.lastDate ? `, la dernière du ${invoices.lastDate}` : ''}. Ce qui est « à venir » plus haut n’y est pas encore.`}
        >
          <Table
            caption="TVA facturée par la SRL"
            rows={[
              { key: 'bakery', label: 'Production de pain', text: 'Les ventes de pain se comptent dans l’application de la boulangerie : ici on voit la TVA, pas ce qui reste aux 4 Sources.', ...bakery },
              {
                key: 'activities',
                label: 'Activités',
                text: `Dont ${formatEuros(activities.openVatCents)} de TVA pour des activités dont on n’a pas retrouvé la date.`,
                ...activities,
              },
              { key: 'others', label: 'Fonctionnement', text: 'Fonctions support, informatique, conception : aucune activité vendue ne leur correspond.', ...others },
            ].filter((group) => group.rows.length > 0)}
            empty={<Empty>Aucune facture de la SRL en {year}.</Empty>}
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
              { key: 'vat', label: 'TVA', align: 'right', render: (group) => <Money cents={group.vatCents} strong /> },
            ]}
            totals={{ label: 'Total', values: { vat: <Money cents={invoices.totalVatCents} strong /> } }}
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

        {leads.length > 0 && (
          <Card title="Pistes à étudier" sub="Des idées à vérifier avec la comptable avant toute décision, pas des conseils.">
            <Table
              caption="Pistes à étudier"
              rows={leads}
              rowKey={(lead) => lead.key}
              columns={[
                {
                  key: 'label',
                  label: 'Piste',
                  mobile: 'title',
                  render: (lead) => (
                    <>
                      <b>{lead.label}</b>
                      <small className="vc-note">{lead.text}</small>
                    </>
                  ),
                },
                { key: 'check', label: 'À vérifier d’abord', render: (lead) => <span className="vc-check">{lead.check}</span> },
                { key: 'gain', label: `Gain au plus, sur ${year}`, align: 'right', render: (lead) => <Money cents={lead.gainCents} strong /> },
              ]}
            />
            <p className="vc-aside">
              <b>Gain au plus</b> : la TVA de {year} que la piste ferait disparaître, avant ses propres coûts. Les pistes se recoupent : leurs gains ne
              s’additionnent pas.
            </p>
          </Card>
        )}

        <Disclosure summary="Comment c’est calculé">
          <ul className="vc-how">
            <li>La TVA se calcule sur ce que la SRL facture (la part de la personne), pas sur ce que paie le client.</li>
            <li>Passe par la SRL toute personne « payée via » une société sur sa fiche, ou dont le relevé est adressé à cette société.</li>
            <li>Une prestation compte à sa date. Tant qu’elle n’est pas reliée à une facture de la SRL, sa TVA est « à venir ».</li>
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
          { key: 'fee', label: 'Rémunération', align: 'right', render: (item) => <Money cents={item.feeCents} /> },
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
