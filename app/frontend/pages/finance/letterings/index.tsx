// Comptabilité › Livres › Lettrage (Michael, 2026-12-22) : les postes ouverts
// des comptes fournisseurs (44) et clients (40), tiers par tiers. Rendu par
// `Finance::LetteringsController#index`.
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Button,
  Card,
  Code,
  Disclosure,
  Empty,
  Money,
  Notice,
  PageHeader,
  SearchableSelect,
  Segmented,
  Status,
  Table,
  type Column,
  type Segment,
  type SelectOption,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'

export type Summary = { id: string; name: string; count: number; dueCents: number; none: boolean; url: string }
export type Line = { id: number; dateLabel: string; reference: string; url: string; label: string; account: string; signedCents: number; locked: boolean; hint: string | null }
export type LetteringProps = { id: number; code: string; author: string | null; dateLabel: string; lines: Line[]; destroyUrl: string }

export type Props = {
  guide: GuideProps
  entities: Segment[]
  sides: Segment[]
  side: 'suppliers' | 'customers'
  startLabel: string | null
  summaries: Summary[]
  party: { id: string; name: string; none: boolean } | null
  openLines: Line[]
  openTotal: number
  letterings: LetteringProps[]
  thirdPartyOptions: SelectOption[]
  indexUrl: string
  createUrl: string
  autoUrl: string
  assignUrl: string
  params: { legalEntityId: number | null; side: string; thirdPartyId: string | null }
}

const debit = (line: Line) => (line.signedCents > 0 ? <Money cents={line.signedCents} /> : null)
const credit = (line: Line) => (line.signedCents < 0 ? <Money cents={-line.signedCents} /> : null)

function Overview({ summaries, side, autoUrl, params }: Pick<Props, 'summaries' | 'side' | 'autoUrl' | 'params'>) {
  const dueLabel = side === 'suppliers' ? 'On doit encore' : 'On attend encore'
  const columns: Column<Summary>[] = [
    {
      key: 'name',
      label: 'Tiers',
      mobile: 'title',
      render: (s) => (
        <>
          <a href={s.url}>{s.name}</a>
          {s.none && <div className="ui-small ui-muted">Des lignes à qui il manque le tiers : à donner avant de lettrer.</div>}
        </>
      ),
    },
    { key: 'count', label: 'Lignes ouvertes', align: 'right', render: (s) => s.count },
    { key: 'due', label: dueLabel, align: 'right', mobile: 'aside', render: (s) => <Money cents={s.dueCents} /> },
  ]
  return (
    <Card
      title="Postes ouverts"
      sub="Par tiers, ce qui n’est pas encore lettré"
      badge={
        <ActionButton
          href={autoUrl}
          data={{ legal_entity_id: params.legalEntityId, side: params.side }}
          small
          icon="check"
          confirm={{
            title: 'Lettrer les paires évidentes ?',
            text: 'Pour chaque tiers : tout ce qui reste ouvert quand le total fait zéro, sinon chaque facture et paiement du même montant. Ça se délettre.',
            confirmLabel: 'Lettrer',
          }}
        >
          Lettrer les paires évidentes
        </ActionButton>
      }
    >
      <Table columns={columns} rows={summaries} rowKey={(s) => s.id} empty={<Empty title="Tout est lettré">Plus aucun poste ouvert de ce côté.</Empty>} />
    </Card>
  )
}

function PartyLines({ lines, autoUrl, createUrl, params }: { lines: Line[]; autoUrl: string; createUrl: string; params: Props['params'] }) {
  const [chosen, setChosen] = useState<number[]>([])
  const toggle = (id: number) => setChosen((ids) => (ids.includes(id) ? ids.filter((x) => x !== id) : [...ids, id]))
  const total = lines.filter((l) => chosen.includes(l.id)).reduce((sum, l) => sum + l.signedCents, 0)
  const balanced = chosen.length >= 2 && total === 0
  const columns: Column<Line>[] = [
    {
      key: 'pick',
      label: 'Choisir',
      hideLabel: true,
      mobile: 'bare',
      render: (l) => (
        <label className="ui-checkbox">
          <input type="checkbox" checked={chosen.includes(l.id)} onChange={() => toggle(l.id)} aria-label={`Choisir la ligne du ${l.dateLabel}`} />
        </label>
      ),
    },
    { key: 'date', label: 'Date', render: (l) => l.dateLabel, mobile: 'line' },
    {
      key: 'label',
      label: 'Écriture',
      mobile: 'title',
      render: (l) => (
        <>
          {l.label}
          <div className="ui-small ui-muted">
            <a href={l.url}>{l.reference}</a> · <Code>{l.account}</Code>
          </div>
        </>
      ),
    },
    { key: 'debit', label: 'Débit', align: 'right', render: debit },
    { key: 'credit', label: 'Crédit', align: 'right', render: credit },
  ]
  return (
    <Card
      title="Lignes ouvertes"
      sub="Coche les lignes qui vont ensemble : leur total doit faire zéro"
      badge={
        <ActionButton href={autoUrl} data={{ legal_entity_id: params.legalEntityId, side: params.side, third_party_id: params.thirdPartyId }} small icon="check">
          Paires évidentes
        </ActionButton>
      }
    >
      <div className="ui-stack">
        <Table columns={columns} rows={lines} rowKey={(l) => l.id} empty={<Empty title="Tout est lettré">Ce tiers n’a plus de ligne ouverte.</Empty>} />
        {lines.length > 0 && (
          <div className="ui-body" aria-live="polite" style={{ display: 'flex', gap: 12, alignItems: 'center', flexWrap: 'wrap' }}>
            <span>
              {chosen.length === 0 ? 'Aucune ligne choisie' : `${chosen.length} ligne${chosen.length > 1 ? 's' : ''} : `}
              {chosen.length > 0 && <strong>{total === 0 ? 'le total fait zéro' : `il reste ${formatCents(Math.abs(total))} au ${total > 0 ? 'débit' : 'crédit'}`}</strong>}
            </span>
            {balanced ? (
              <ActionButton href={createUrl} data={{ line_ids: chosen }} variant="primary" icon="check" onDone={() => setChosen([])}>
                Lettrer la sélection
              </ActionButton>
            ) : (
              <Button variant="primary" icon="check" disabled>
                Lettrer la sélection
              </Button>
            )}
          </div>
        )}
      </div>
    </Card>
  )
}

function AssignLines({ lines, options, assignUrl }: { lines: Line[]; options: SelectOption[]; assignUrl: string }) {
  const [picked, setPicked] = useState<Record<number, string>>({})
  const columns: Column<Line>[] = [
    { key: 'date', label: 'Date', render: (l) => l.dateLabel, mobile: 'line' },
    {
      key: 'label',
      label: 'Écriture',
      mobile: 'title',
      render: (l) => (
        <>
          {l.label}
          <div className="ui-small ui-muted">
            {l.hint ? `${l.hint} · ` : ''}
            <a href={l.url}>{l.reference}</a> · <Code>{l.account}</Code>
          </div>
        </>
      ),
    },
    { key: 'debit', label: 'Débit', align: 'right', render: debit },
    { key: 'credit', label: 'Crédit', align: 'right', render: credit },
    {
      key: 'party',
      label: 'Tiers',
      render: (l) =>
        l.locked ? (
          <Status kind="off" label="Exercice clôturé" />
        ) : (
          <div style={{ display: 'flex', gap: 8, alignItems: 'end', minWidth: 280 }}>
            <SearchableSelect label="Tiers" hideLabel options={options} value={picked[l.id] ?? ''} onChange={(value) => setPicked({ ...picked, [l.id]: value })} />
            {picked[l.id] ? (
              <ActionButton href={assignUrl} data={{ line_id: l.id, third_party_id: picked[l.id] }} small>
                Donner
              </ActionButton>
            ) : (
              <Button small disabled>
                Donner
              </Button>
            )}
          </div>
        ),
    },
  ]
  return (
    <Card title="Lignes sans tiers" sub="Donne à chacune le tiers qu’elle paie : elle pourra ensuite se lettrer">
      <Table columns={columns} rows={lines} rowKey={(l) => l.id} empty={<Empty title="Plus aucune ligne sans tiers">Toutes les lignes ont leur tiers.</Empty>} />
    </Card>
  )
}

function Letterings({ letterings }: { letterings: LetteringProps[] }) {
  if (letterings.length === 0) return null
  return (
    <Disclosure summary="Déjà lettrées" count={letterings.length}>
      <div className="ui-stack">
        {letterings.map((lettering) => (
          <div key={lettering.id} className="ui-stack" style={{ gap: 6 }}>
            <div style={{ display: 'flex', gap: 12, alignItems: 'center', flexWrap: 'wrap' }}>
              <strong>
                Lettrage <Code>{lettering.code}</Code>
              </strong>
              <span className="ui-small ui-muted">
                {lettering.dateLabel}
                {lettering.author ? ` · ${lettering.author}` : ''}
              </span>
              <ActionButton
                href={lettering.destroyUrl}
                method="delete"
                small
                variant="ghost"
                confirm={{ title: `Délettrer ${lettering.code} ?`, text: 'Ses lignes redeviennent ouvertes. Les écritures ne changent pas.', confirmLabel: 'Délettrer' }}
              >
                Délettrer
              </ActionButton>
            </div>
            <ul className="ui-small" style={{ margin: 0, paddingLeft: '1.25rem' }}>
              {lettering.lines.map((l) => (
                <li key={l.id}>
                  {`${l.dateLabel} · ${l.label} · ${l.signedCents > 0 ? 'débit' : 'crédit'} ${formatCents(Math.abs(l.signedCents))}`}
                </li>
              ))}
            </ul>
          </div>
        ))}
      </div>
    </Disclosure>
  )
}

export default function Index(props: Props) {
  const { guide, entities, sides, side, startLabel, summaries, party, openLines, openTotal, letterings, thirdPartyOptions, indexUrl, createUrl, autoUrl, assignUrl, params } = props
  const partial = openTotal > openLines.length

  return (
    <>
      <Head title={party ? `Lettrage · ${party.name}` : 'Lettrage'} />
      <PageHeader
        dense
        title={party ? party.name : 'Lettrage'}
        crumbs={party ? [{ label: 'Lettrage', href: indexUrl }, { label: party.name }] : undefined}
        phrase={`Pointer chaque facture avec ce qui la paie${startLabel ? `, depuis l’à-nouveau du ${startLabel}` : ''}.`}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div style={{ display: 'flex', gap: 12, flexWrap: 'wrap' }}>
          <Segmented label="Structure" items={entities} />
          <Segmented label="Côté" items={sides} />
        </div>
        {partial && <Notice tone="todo">{`Les ${openLines.length} premières lignes sur ${openTotal} : lettre ou donne un tiers, la suite vient ensuite.`}</Notice>}
        {!party && <Overview summaries={summaries} side={side} autoUrl={autoUrl} params={params} />}
        {party?.none && <AssignLines lines={openLines} options={thirdPartyOptions} assignUrl={assignUrl} />}
        {party && !party.none && (
          <>
            <PartyLines key={party.id} lines={openLines} autoUrl={autoUrl} createUrl={createUrl} params={params} />
            <Letterings letterings={letterings} />
          </>
        )}
      </div>
    </>
  )
}
