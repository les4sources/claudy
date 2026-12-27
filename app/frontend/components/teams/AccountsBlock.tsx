// Les comptes du pôle, en tête de sa page (Michael, 2026-10-18) : comment il va,
// où il en est de son budget, ce qui attend son oui.
import { formatEuros } from '../../utils/money'
import { Button, Card, Empty, Facts, Money, Notice, Segmented, Status, Table } from '../ui'
import { MonthBars } from './MonthBars'
import type { Accounts } from './types'

const signed = (cents: number) => <Money cents={cents} signed whole />

export function AccountsBlock({ accounts }: { accounts: Accounts }) {
  const { year, subTeams, months, byTeam, urls } = accounts
  return (
    <section className="ui-stack" id="comptes" aria-labelledby="comptes-t">
      <header className="ui-team-h">
        <div>
          <h2 className="ui-h2" id="comptes-t">
            Comptes {year}
          </h2>
          <p className="ui-muted ui-small">
            {subTeams.length > 0
              ? `Ce pôle et ceux qu’il regroupe (${subTeams.join(', ')}), toutes structures confondues.`
              : 'Toutes structures confondues, d’après les écritures rattachées au pôle.'}
          </p>
        </div>
        <Segmented
          label="Quelle année"
          items={[
            { label: String(year - 1), href: urls.previous },
            { label: String(year), href: urls.current, current: true },
            { label: String(year + 1), href: urls.next },
          ]}
        />
      </header>
      <Gaps accounts={accounts} />
      <div className="ui-team-3">
        <Health accounts={accounts} />
        <Budget accounts={accounts} />
        <ToValidate accounts={accounts} />
      </div>
      {months.some(({ revenueCents, expenseCents }) => revenueCents > 0 || expenseCents > 0) && (
        <Card title="Mois par mois">
          <MonthBars months={months} year={year} />
        </Card>
      )}
      {byTeam.length > 0 && (
        <Card title="Par pôle">
          <Table
            caption={`Les comptes ${year} de chaque pôle regroupé`}
            rows={byTeam}
            rowKey={(row) => row.id}
            columns={[
              { key: 'name', label: 'Pôle', render: ({ name, url }) => (url ? <a href={url}>{name}</a> : name) },
              { key: 'revenue', label: 'Produits', align: 'right', render: ({ revenueCents }) => <Money cents={revenueCents} whole /> },
              { key: 'expense', label: 'Charges', align: 'right', render: ({ expenseCents }) => <Money cents={expenseCents} whole /> },
              { key: 'net', label: 'Résultat', align: 'right', mobile: 'aside', render: ({ netCents }) => signed(netCents) },
            ]}
          />
        </Card>
      )}
    </section>
  )
}

// Sans ce rappel, les chiffres ont l'air complets.
function Gaps({ accounts: { gaps, year, urls } }: { accounts: Accounts }) {
  if (!gaps) return null
  const { pendingCount, unassigned } = gaps
  return (
    <Notice
      tone="todo"
      title="Chiffres incomplets"
      action={
        pendingCount > 0 &&
        urls.unallocated && (
          <Button small href={urls.unallocated}>
            Affecter
          </Button>
        )
      }
    >
      {pendingCount > 0 && (
        <p>
          {pendingCount === 1 ? '1 ligne de trésorerie attend encore d’être affectée' : `${pendingCount} lignes de trésorerie attendent encore d’être affectées`} à un pôle.
        </p>
      )}
      {unassigned && (
        <p>
          En {year}, {formatEuros(unassigned.expenseCents)} de charges et {formatEuros(unassigned.revenueCents)} de produits sont au grand livre sans pôle.
        </p>
      )}
      <p>Une partie peut revenir à ce pôle : son résultat réel peut être meilleur ou pire.</p>
    </Notice>
  )
}

function Health({ accounts: { health, year, currentYear } }: { accounts: Accounts }) {
  const { previous, upcomingCents } = health
  return (
    <Card title="Santé financière">
      <Status kind={health.kind} label={health.label} />
      <p className="ui-team-fig">
        <strong>{signed(health.netCents)}</strong>
        <span className="ui-muted ui-small">
          Résultat {year}
          {currentYear && ' à ce jour'}
        </span>
      </p>
      <Facts
        items={[
          { label: 'Produits', value: <Money cents={health.revenueCents} whole /> },
          { label: 'Charges', value: <Money cents={health.expenseCents} whole /> },
          ...(upcomingCents === 0
            ? []
            : [
                { label: 'Encore à venir', value: signed(-upcomingCents) },
                { label: 'Résultat attendu', value: signed(health.projectedNetCents) },
              ]),
        ]}
      />
      {upcomingCents !== 0 && <p className="ui-hint">À venir : les factures et notes de frais pas encore au grand livre.</p>}
      <p className="ui-hint">
        {previous ? (
          <>
            {currentYear ? `À la même date en ${year - 1}` : `En ${year - 1}`} : {signed(previous.netCents)} (produits {formatEuros(previous.revenueCents)}, charges{' '}
            {formatEuros(previous.expenseCents)}).
          </>
        ) : (
          `Aucune écriture pour ce pôle en ${year - 1} à comparer.`
        )}
      </p>
    </Card>
  )
}

function Budget({ accounts }: { accounts: Accounts }) {
  const { budget, health, year, currentYear, elapsedPercent, urls } = accounts
  if (!budget) {
    return (
      <Card title={`Budget ${year}`}>
        <p className="ui-body">Pas encore de budget pour {year}. Sans lui, la santé du pôle ne se juge que sur son résultat.</p>
        {urls.budget && (
          <div className="ui-set-after">
            <Button small variant="primary" href={urls.budget}>
              Fixer le budget {year}
            </Button>
          </div>
        )}
      </Card>
    )
  }
  const elapsed = currentYear ? elapsedPercent : null
  return (
    <Card title={`Budget ${year}`}>
      <Gauge label="Produits" actual={health.revenueCents} planned={budget.revenueCents} elapsed={elapsed} color="var(--ui-teal-soft)" />
      <Gauge label="Charges" actual={health.expenseCents} planned={budget.expenseCents} elapsed={elapsed} color="#d08a63" />
      <Facts
        items={[
          { label: 'Résultat prévu', value: signed(budget.netCents) },
          ...(currentYear ? [{ label: 'Prévu à ce stade', value: signed(budget.expectedNetCents) }] : []),
        ]}
      />
      {currentYear && (
        <p className="ui-hint">Le trait marque la part de l’année écoulée, {elapsedPercent} %. Un pôle saisonnier peut s’en écarter sans que ce soit grave.</p>
      )}
      {budget.notes && <p className="ui-team-note">{budget.notes}</p>}
      {(urls.budget ?? urls.budgetDetail) && (
        <div className="ui-set-after">
          <Button small href={(urls.budget ?? urls.budgetDetail) as string}>
            {urls.budget ? 'Modifier le budget' : 'Voir le budget détaillé'}
          </Button>
        </div>
      )}
    </Card>
  )
}

// Le réel sur le prévu ; au-delà de 100 %, la barre reste pleine et le chiffre le dit.
function Gauge({ label, actual, planned, elapsed, color }: { label: string; actual: number; planned: number; elapsed: number | null; color: string }) {
  const percent = planned > 0 ? Math.round((actual * 100) / planned) : null
  return (
    <div className="ui-team-g">
      <p>
        <strong>{label}</strong>
        <span>
          {formatEuros(actual)} sur {formatEuros(planned)}
          {percent !== null && ` (${percent} %)`}
        </span>
      </p>
      <span className="ui-team-g-b" aria-hidden="true">
        <i style={{ width: `${Math.min(100, Math.max(0, percent ?? 0))}%`, background: color }} />
        {elapsed !== null && <b style={{ left: `${elapsed}%` }} />}
      </span>
    </div>
  )
}

function ToValidate({ accounts: { toValidate, inPreparation, urls } }: { accounts: Accounts }) {
  const { count, totalCents, invoices } = toValidate
  const preparing = [
    inPreparation.invoicesCents !== 0 && `${formatEuros(inPreparation.invoicesCents)} de factures`,
    inPreparation.expenseReportsCents !== 0 && `${formatEuros(inPreparation.expenseReportsCents)} de notes de frais`,
  ].filter(Boolean)
  return (
    <Card title="Dépenses à valider" waiting={count}>
      {count === 0 ? (
        <Empty>Rien n’attend le oui du pôle.</Empty>
      ) : (
        <>
          <p className="ui-body">
            {count === 1 ? '1 facture attend' : `${count} factures attendent`} la validation du pôle, {formatEuros(totalCents)} au total. Sans réponse, rien ne se paie.
          </p>
          <ul className="ui-team-inv">
            {invoices.map((invoice) => (
              <li key={invoice.id}>
                <span>
                  <a href={invoice.url}>{invoice.name}</a>
                  <small>{[invoice.date, invoice.team].filter(Boolean).join(', ')}</small>
                </span>
                <Money cents={invoice.totalCents} />
              </li>
            ))}
          </ul>
          {urls.toValidate && (
            <div className="ui-set-after">
              <Button small variant="primary" href={urls.toValidate}>
                {count > invoices.length ? `Voir les ${count} factures` : 'Voir et valider'}
              </Button>
            </div>
          )}
        </>
      )}
      {preparing.length > 0 && <p className="ui-hint">Encore en préparation à la comptabilité, sur ce pôle : {preparing.join(' et ')}.</p>}
    </Card>
  )
}

// D'où viennent les chiffres : les dernières affectations de trésorerie de
// l'année. Au-delà, on va à la balance analytique.
export function Movements({ accounts: { movements, year, urls } }: { accounts: Accounts }) {
  return (
    <Card title={`Derniers mouvements ${year}`} sub="Les dernières affectations de trésorerie du pôle.">
      <Table
        caption={`Derniers mouvements ${year}`}
        rows={movements}
        rowKey={(row) => row.id}
        empty={<Empty>Aucune affectation de trésorerie sur ce pôle en {year}.</Empty>}
        columns={[
          {
            key: 'label',
            label: 'Libellé',
            render: ({ label, team }) => (
              <span className="ui-set-who">
                {label}
                {team && <small>{team}</small>}
              </span>
            ),
          },
          { key: 'date', label: 'Date', render: ({ date }) => <span className="ui-nowrap">{date}</span> },
          { key: 'account', label: 'Compte', render: ({ accountCode, accountName }) => `${accountCode} ${accountName}` },
          { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: ({ amountCents }) => <Money cents={amountCents} /> },
        ]}
      />
      {urls.analyticBalance && (
        <div className="ui-set-after">
          <Button small href={urls.analyticBalance}>
            Balance analytique {year}
          </Button>
        </div>
      )}
    </Card>
  )
}

