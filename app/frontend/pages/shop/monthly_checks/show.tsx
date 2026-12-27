// Le contrôle d'un mois : un bloc par carnet, la ventilation de la « Caisse
// épicerie », et les comptages de caisse. Rendu par
// `Shop::MonthlyChecksController#show` (`Settings::ShopMonthlyCheckProps`).
import { Head, Link } from '@inertiajs/react'

import { Gap } from '../../../components/settings/Gap'
import { Notebook, type NotebookProps } from '../../../components/settings/Notebook'
import { ActionButton, Badge, Card, Empty, Facts, Money, Notice, PageHeader, Status, Table } from '../../../components/ui'

type Step = { label: string; url: string }
type Ventilation = {
  declared: { label: string; cents: number }[]
  declaredTotalCents: number
  consignors: { name: string; cents: number; url: string }[]
  blocker: string | null
  lines: { id: number; date: string; label: string; cents: number; url: string; parts: { label: string; cents: number }[]; applied: boolean }[]
  pending: number
}

export type Props = {
  month: string
  checks: NotebookProps[]
  ventilation: Ventilation
  cashCounts: { id: number; date: string; draft: boolean; differenceCents: number }[]
  urls: { index: string; consignors: string; settings: string; previous: Step; next: Step; ventilate: string; cashCounts: string; newCashCount: string }
}

export default function Show({ month, checks, ventilation, cashCounts, urls }: Props) {
  return (
    <>
      <Head title={`Carnets, ${month}`} />
      <PageHeader
        crumbs={[{ label: 'Dépôt-vente', href: urls.consignors }, { label: 'Contrôle mensuel', href: urls.index }, { label: month }]}
        title={`Carnets, ${month}`}
        actions={
          <>
            <Link className="ui-btn ui-btn-g" href={urls.previous.url}>
              ← {urls.previous.label}
            </Link>
            <Link className="ui-btn ui-btn-g" href={urls.next.url}>
              {urls.next.label} →
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <div className="ui-set-halves">
          {checks.map((check) => (
            <Notebook key={`${month}-${check.channel}-${check.state}`} check={check} settingsUrl={urls.settings} />
          ))}
        </div>
        <VentilationCard ventilation={ventilation} url={urls.ventilate} />
        <Card title="Comptages de la caisse du domaine" sub="Le garde-fou des espèces : c’est dans cette caisse que tombent les lignes « Caisse épicerie ».">
          <Table
            caption="Les comptages du mois"
            rows={cashCounts}
            rowKey={(count) => count.id}
            empty={
              <Empty>
                <span className="ui-body">
                  Aucun comptage ce mois-ci. <a href={urls.newCashCount}>Compter la caisse</a>
                </span>
              </Empty>
            }
            columns={[
              { key: 'date', label: 'Date', render: ({ date }) => date },
              { key: 'draft', label: 'Statut', mobile: 'bare', render: ({ draft }) => <Status kind={draft ? 'pre' : 'ok'} label={draft ? 'Brouillon' : 'Validé'} /> },
              { key: 'difference', label: 'Écart', align: 'right', mobile: 'aside', render: ({ differenceCents }) => <Gap cents={differenceCents} /> },
            ]}
          />
          {cashCounts.length > 0 && (
            <p className="ui-body">
              <a href={urls.cashCounts}>Tous les comptages</a>
            </p>
          )}
        </Card>
      </div>
    </>
  )
}

function VentilationCard({ ventilation: { declared, declaredTotalCents, consignors, blocker, lines, pending }, url }: { ventilation: Ventilation; url: string }) {
  const linesLabel = pending === 1 ? '1 ligne' : `${pending} lignes`
  return (
    <Card title="Ventiler la caisse épicerie" sub="Les lignes « Caisse épicerie » de la caisse du domaine, réparties entre les carnets selon les espèces déclarées.">
      <div className="ui-set-split is-flip">
        <div>
          <Facts items={[...declared.map(({ label, cents }) => ({ label, value: <Money cents={cents} /> })), { label: 'Espèces déclarées', value: <Money cents={declaredTotalCents} strong /> }]} />
          {consignors.map((consignor) => (
            <p key={consignor.url} className="ui-body">
              <a href={consignor.url}>{consignor.name}</a> : <Money cents={consignor.cents} />
            </p>
          ))}
        </div>
        <div className="ui-stack">
          {lines.length > 0 && blocker && <Notice tone="todo">{blocker}</Notice>}
          <Table
            caption="Les lignes « Caisse épicerie » du mois"
            rows={lines}
            rowKey={(line) => line.id}
            empty={<Empty>Aucune ligne « Caisse épicerie » dans la caisse du domaine ce mois-ci.</Empty>}
            columns={[
              {
                key: 'line',
                label: 'Ligne',
                render: (line) => (
                  <span className="ui-set-who">
                    <a href={line.url}>{line.label}</a>
                    <small>{line.date}</small>
                  </span>
                ),
              },
              {
                key: 'parts',
                label: 'Répartition',
                mobile: 'bare',
                render: ({ parts, applied }) => (
                  <span className="ui-badges">
                    {parts.map((part) => (
                      <Badge key={part.label}>
                        {part.label} <Money cents={part.cents} />
                      </Badge>
                    ))}
                    {applied && <Status kind="ok" label="Ventilée" />}
                  </span>
                ),
              },
              { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: ({ cents }) => <Money cents={cents} strong /> },
            ]}
          />
          {pending > 0 && (
            <ActionButton
              variant="primary"
              href={url}
              confirm={{ title: `Ventiler ${linesLabel} de caisse ?`, text: 'Une ligne déjà comptabilisée est contre-passée puis repassée.', confirmLabel: 'Ventiler' }}
            >
              {`Ventiler ${linesLabel}`}
            </ActionButton>
          )}
          {!blocker && lines.length > 0 && pending === 0 && <Status kind="ok" label="Toute la caisse épicerie du mois est ventilée" />}
        </div>
      </div>
    </Card>
  )
}
