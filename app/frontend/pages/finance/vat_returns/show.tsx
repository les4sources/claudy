// Comptabilité › Clôture › TVA › un trimestre (Michael, 2026-12-22) : les
// grilles à recopier dans Intervat, les pièces qui les composent, et le dépôt
// à noter. Rendu par `Finance::VatReturnsController#show`.
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import { Amount, parts, type Detail } from '../../../components/finance/Amount'
import { VatHeader, type VatScope } from '../../../components/finance/VatHeader'
import {
  ActionButton,
  Badge,
  Button,
  Card,
  Code,
  DateField,
  Empty,
  Money,
  MoneyField,
  Notice,
  SearchableSelect,
  Table,
  type Column,
  type SelectOption,
} from '../../../components/ui'
import { centsToInput, formatCents, toCents } from '../../../utils/money'
import { keep } from '../../../utils/visits'
import type { Quarter } from './index'

export type GridRow = { grid: string; label: string; cents: number; detail: string | Detail }
export type Operation = {
  id: number
  dateLabel: string
  reference: string
  label: string
  url: string
  thirdParty: string | null
  baseCents: number
  vatCents: number
  grids: string[]
  needs: string | null
  late: boolean
  out: boolean
  nature: 'normal' | 'credit_note' | 'regularisation'
  treatment: string | null
  choices: SelectOption[]
}
export type Filing = {
  filed: boolean
  filedLabel?: string
  declaredCents?: number
  by?: string | null
  reopenable?: boolean
  possible?: boolean
  today?: string
}

export type Props = VatScope & {
  quarter: Quarter & { rangeLabel: string }
  sections: { title: string; rows: GridRow[] }[]
  dueCents: number
  deductibleCents: number
  balanceCents: number
  negativeGrids: string[]
  operations: Operation[]
  withoutDocument: { purchasesCents: number; salesCents: number; details: { purchases: string; sales: string } }
  filing: Filing
  urls: { index: string; treat: string; file: string }
  legalEntityId: number
}

const gridColumns: Column<GridRow>[] = [
  { key: 'grid', label: 'Grille', mobile: 'bare', render: (r) => <Code>{r.grid}</Code> },
  { key: 'label', label: 'Contenu', mobile: 'title', render: (r) => r.label },
  { key: 'cents', label: 'Montant', align: 'right', mobile: 'aside', render: (r) => <Amount cents={r.cents} detail={r.detail} /> },
]

function Grids({ sections, dueCents, deductibleCents, balanceCents }: Pick<Props, 'sections' | 'dueCents' | 'deductibleCents' | 'balanceCents'>) {
  const filled = sections.filter((section) => section.rows.length > 0)
  const toPay = balanceCents >= 0
  const gridsOf = (title: string) => parts(title, (sections.find((section) => section.title === title)?.rows ?? []).map((row) => [`${row.grid} · ${row.label}`, row.cents, row.detail]))
  const [due, deductible] = [gridsOf('TVA due'), gridsOf('TVA déductible')]
  const balance = toPay
    ? parts('À payer à l’État', [['TVA due', dueCents, due], ['TVA déductible', deductibleCents, deductible, 'minus']])
    : parts('À récupérer de l’État', [['TVA déductible', deductibleCents, deductible], ['TVA due', dueCents, due, 'minus']])
  const result: GridRow[] = [
    { grid: 'XX', label: 'Total de la TVA due', cents: dueCents, detail: due },
    { grid: 'YY', label: 'Total de la TVA déductible', cents: deductibleCents, detail: deductible },
    { grid: toPay ? '71' : '72', label: toPay ? 'À payer à l’État' : 'À récupérer de l’État', cents: Math.abs(balanceCents), detail: balance },
  ]
  return (
    <Card title="Les grilles" sub="À recopier dans Intervat ; une grille absente reste vide">
      {filled.length === 0 ? (
        <Empty title="Rien à déclarer">Aucune vente ni aucun achat avec TVA dans ce trimestre. La déclaration se dépose quand même, à zéro.</Empty>
      ) : (
        <div className="ui-body" style={{ display: 'grid', gap: 24, gridTemplateColumns: 'repeat(auto-fit, minmax(min(100%, 380px), 1fr))', alignItems: 'start' }}>
          {[...filled, { title: 'Le solde', rows: result }].map((section) => (
            <section key={section.title}>
              <h3 className="ui-small ui-muted" style={{ margin: '0 0 4px' }}>
                {section.title}
              </h3>
              <Table caption={section.title} columns={gridColumns} rows={section.rows} rowKey={(r) => r.grid} />
            </section>
          ))}
        </div>
      )}
    </Card>
  )
}

function Treatment({ operation, treatUrl, legalEntityId }: { operation: Operation; treatUrl: string; legalEntityId: number }) {
  const choose = (value: string) => {
    if (value === (operation.treatment ?? '')) return
    router.patch(treatUrl, { journal_entry_id: operation.id, treatment: value, legal_entity_id: legalEntityId }, keep)
  }
  return (
    <div style={{ minWidth: 260 }}>
      <SearchableSelect
        label={`Régime de ${operation.reference}`}
        hideLabel
        clearable
        options={operation.choices}
        value={operation.treatment ?? ''}
        onChange={choose}
        placeholder={operation.needs ? 'Choisir le régime…' : 'Automatique'}
      />
    </div>
  )
}

function Operations({ title, sub, operations, treatUrl, legalEntityId, empty }: { title: string; sub?: string; operations: Operation[]; treatUrl: string; legalEntityId: number; empty: string }) {
  const editable = operations.some((operation) => operation.choices.length > 0)
  const columns: Column<Operation>[] = [
    {
      key: 'label',
      label: 'Pièce',
      render: (o) => (
        <>
          {o.label}
          <div className="ui-small ui-muted">
            {`${o.dateLabel} · `}
            <a href={o.url}>{o.reference}</a>
            {o.thirdParty ? ` · ${o.thirdParty}` : ''}
          </div>
          {o.needs && <div className="ui-small">{o.needs}</div>}
        </>
      ),
    },
    {
      key: 'grids',
      label: 'Grilles',
      render: (o) => (
        <span style={{ display: 'inline-flex', gap: 4, flexWrap: 'wrap' }}>
          {o.grids.map((grid) => (
            <Code key={grid}>{grid}</Code>
          ))}
          {o.out && <Badge>Hors déclaration</Badge>}
          {o.late && <Badge tone="yellow">Arrivée en retard</Badge>}
          {o.nature === 'credit_note' && <Badge>Note de crédit</Badge>}
          {o.nature === 'regularisation' && <Badge>Régularisation</Badge>}
        </span>
      ),
    },
    { key: 'base', label: 'Hors TVA', align: 'right', render: (o) => <Money cents={o.baseCents} /> },
    { key: 'vat', label: 'TVA', align: 'right', mobile: 'aside', render: (o) => <Money cents={o.vatCents} /> },
  ]
  if (editable) columns.push({ key: 'treatment', label: 'Régime', render: (o) => <Treatment key={`${o.id}-${o.treatment}`} operation={o} treatUrl={treatUrl} legalEntityId={legalEntityId} /> })
  return (
    <Card title={title} sub={sub}>
      <Table columns={columns} rows={operations} rowKey={(o) => o.id} empty={<Empty title={empty}>Le grand livre n’a aucune vente ni aucun achat ici.</Empty>} />
    </Card>
  )
}

function FilingCard({ filing, quarter, balanceCents, urls, legalEntityId, pending }: Pick<Props, 'filing' | 'quarter' | 'balanceCents' | 'urls' | 'legalEntityId'> & { pending: number }) {
  const [filedOn, setFiledOn] = useState(filing.today ?? '')
  const [declared, setDeclared] = useState(centsToInput(balanceCents))
  const cents = toCents(declared)

  if (filing.filed) {
    const gap = (filing.declaredCents ?? 0) - balanceCents
    return (
      <Notice
        tone="ok"
        title={`Déposée le ${filing.filedLabel}${filing.by ? ` par ${filing.by}` : ''}`}
        action={
          filing.reopenable ? (
            <ActionButton
              href={urls.file}
              method="delete"
              data={{ legal_entity_id: legalEntityId }}
              small
              confirm={{ title: `Rouvrir le ${quarter.label} ?`, text: 'Les grilles se recalculeront. Intervat ne change pas : il faudra y déposer une déclaration corrigée.', confirmLabel: 'Rouvrir' }}
            >
              Rouvrir
            </ActionButton>
          ) : undefined
        }
      >
        {`Solde déclaré : ${formatCents(filing.declaredCents ?? 0)}`}
        {gap === 0 ? '. Les grilles sont figées.' : `, soit ${formatCents(Math.abs(gap))} de ${gap > 0 ? 'plus' : 'moins'} que les grilles calculées ici.`}
      </Notice>
    )
  }
  if (!quarter.over) return <Notice title="Trimestre en cours">{`Les grilles bougent encore. À déposer et payer pour le ${quarter.dueLabel}.`}</Notice>
  if (pending > 0) return null

  return (
    <Card title="Noter le dépôt" sub="Une fois la déclaration envoyée dans Intervat">
      <div className="ui-body" style={{ display: 'flex', gap: 12, alignItems: 'flex-start', flexWrap: 'wrap' }}>
        <DateField label="Déposée le" value={filedOn} onChange={(event) => setFiledOn(event.target.value)} />
        <MoneyField label="Solde déclaré" hint="Négatif si l’État nous doit" value={declared} onChange={(event) => setDeclared(event.target.value)} />
        <div style={{ paddingTop: 26 }}>
          {cents === null || filedOn === '' ? (
            <Button variant="primary" disabled>
              Noter le dépôt
            </Button>
          ) : (
            <ActionButton
              href={urls.file}
              data={{ legal_entity_id: legalEntityId, vat_return: { filed_on: filedOn, declared_cents: cents } }}
              variant="primary"
              icon="check"
              confirm={{ title: `${quarter.label} : dépôt fait ?`, text: 'Les grilles se figent. Une pièce arrivée ensuite ira dans le trimestre suivant.', confirmLabel: 'Noter le dépôt' }}
            >
              Noter le dépôt
            </ActionButton>
          )}
        </div>
      </div>
    </Card>
  )
}

export default function Show(props: Props) {
  const { quarter, sections, dueCents, deductibleCents, balanceCents, negativeGrids, operations, withoutDocument, filing, urls, legalEntityId, ...scope } = props
  const pending = operations.filter((operation) => operation.needs)
  const counted = operations.filter((operation) => !operation.needs)
  const { purchasesCents, salesCents } = withoutDocument

  return (
    <>
      <Head title={`TVA · ${quarter.label}`} />
      <div className="ui-stack">
        <VatHeader scope={scope} title={`TVA, ${quarter.label}`} crumbs={[{ label: 'TVA', href: urls.index }, { label: quarter.label }]} phrase={`${scope.entityName}, ${quarter.rangeLabel}.`} />
        {pending.length > 0 && (
          <>
            <Notice tone="todo" title={`${pending.length} pièce${pending.length > 1 ? 's' : ''} à préciser`}>
              Le grand livre ne dit pas dans quelle grille {pending.length > 1 ? 'elles vont. Elles ne comptent' : 'elle va. Elle ne compte'} pas encore dans les montants ci-dessous.
            </Notice>
            <Operations title="À préciser" operations={pending} treatUrl={urls.treat} legalEntityId={legalEntityId} empty="Rien à préciser" />
          </>
        )}
        {negativeGrids.length > 0 && (
          <Notice tone="no" title="Une grille est négative">
            {`Intervat refuse un montant négatif (grille ${negativeGrids.join(', ')}). Regarde les notes de crédit et les corrections de ce trimestre avec la comptable.`}
          </Notice>
        )}
        <Grids sections={sections} dueCents={dueCents} deductibleCents={deductibleCents} balanceCents={balanceCents} />
        <FilingCard key={`${quarter.key}-${balanceCents}-${filing.filed}`} filing={filing} quarter={quarter} balanceCents={balanceCents} urls={urls} legalEntityId={legalEntityId} pending={pending.length} />
        {(purchasesCents > 0 || salesCents > 0) && (
          <Notice title="Payé ou reçu sans facture">
            {purchasesCents > 0 && (
              <>
                <Amount cents={purchasesCents} detail={withoutDocument.details.purchases} /> d’achats payés directement par la banque ou la caisse : sans facture encodée, leur TVA n’est pas récupérée.{' '}
              </>
            )}
            {salesCents > 0 && (
              <>
                <Amount cents={salesCents} detail={withoutDocument.details.sales} /> de recettes encaissées sans facture : leur TVA n’est pas comptée.
              </>
            )}
          </Notice>
        )}
        <Operations title="Les pièces comptées" sub="Chaque vente et chaque achat, avec les grilles où il va" operations={counted} treatUrl={urls.treat} legalEntityId={legalEntityId} empty="Aucune pièce" />
      </div>
    </>
  )
}
