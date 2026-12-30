// Comptabilité › Clôture › Montants reportés (demande de Gaëlle, 2026-12-30) :
// ce que l'année d'avant a laissé sur les comptes 490 à 493 et 404, et pour
// chaque montant encore ouvert, les mouvements du même montant qui le soldent.
// Rendu par `Finance::CarriedItemsController#index`.
import { Head } from '@inertiajs/react'

import { Amount, type Detail } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, Code, Disclosure, Empty, Money, Notice, PageHeader, Segmented, Stat, Stats, Status, Table, type Column, type Segment } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

export type Candidate = {
  key: string
  label: string
  sub: string | null
  dateLabel: string
  place: string
  placeName: string
  pending: boolean
  // Ce que le geste fait au résultat de l'exercice.
  effect: 'up' | 'down' | null
  cents: number
  url: string | null
  refusal: string | null
  settleUrl: string
}

type Settlement = { label: string; sub: string; dateLabel: string; cents: number; entryId: number }

export type Item = {
  id: number
  label: string
  dateLabel: string
  reference: string
  entryId: number
  thirdParty: string | null
  cents: number
  openCents: number
  settlements: Settlement[]
}

export type OpenItem = Item & { candidates: Candidate[]; candidateCount: number; manualUrl: string | null }

export type Account = {
  id: number
  code: string
  name: string
  settledBy: 'incoming' | 'outgoing' | 'reversal'
  inactive: boolean
  carriedCents: number
  openCents: number
  ledgerUrl: string
  openItems: OpenItem[]
  settledItems: Item[]
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  years: Segment[]
  year: { label: string; closed: boolean } | null
  accounts: Account[]
}

const WAITING = {
  incoming: 'De l’argent qu’on attendait encore',
  outgoing: 'Une charge qu’il restait à payer',
  reversal: 'Déjà payé l’année d’avant : à extourner',
}

const entryDetail = (item: Item): Detail => ({ title: item.label, over: item.reference, rows: [{ key: 'line', label: item.label, sub: item.reference, dateLabel: item.dateLabel, cents: item.cents, entryId: item.entryId }] })

const settledDetail = (item: Item): Detail => ({ title: 'Ce qui l’a soldé', over: item.label, rows: item.settlements.map((s, index) => ({ key: String(index), ...s })) })

const openDetail = (item: Item): Detail =>
  item.settlements.length === 0
    ? entryDetail(item)
    : {
        title: 'Encore ouvert',
        over: item.label,
        rows: [
          { key: 'carried', label: 'Montant reporté', cents: item.cents, detail: entryDetail(item) },
          { key: 'settled', label: 'Déjà soldé, à retrancher', cents: item.openCents - item.cents, minus: true, detail: settledDetail(item) },
        ],
      }

const itemsDetail = (title: string, account: Account, pick: (item: Item) => number): Detail => ({
  title,
  over: `${account.code} ${account.name}`,
  rows: [...account.openItems, ...account.settledItems].filter((item) => pick(item) !== 0).map((item) => ({ key: String(item.id), label: item.label, sub: item.reference, dateLabel: item.dateLabel, cents: pick(item), entryId: item.entryId })),
})

function confirmText(candidate: Candidate, account: Account, year: string) {
  if (candidate.pending) return `La ligne du ${candidate.dateLabel} (${formatCents(candidate.cents)}) sera affectée en entier au ${account.code}, puis comptabilisée.`

  const effect = candidate.effect && ` Le résultat ${year} ${candidate.effect === 'down' ? 'baisse' : 'monte'} de ${formatCents(candidate.cents)} : ce montant était déjà compté l’année d’avant.`
  return `La ligne du ${candidate.dateLabel} passe du ${candidate.place} au ${account.code}, sur place, sans nouvelle écriture.${effect ?? ''}`
}

function Candidates({ item, account, year }: { item: OpenItem; account: Account; year: string }) {
  const columns: Column<Candidate>[] = [
    {
      key: 'label',
      label: 'Mouvement du même montant',
      mobile: 'title',
      render: (c) => (
        <>
          {c.url ? <a href={c.url}>{c.label}</a> : c.label}
          {c.sub && c.sub !== c.label && <span className="ui-bk-under">{c.sub}</span>}
        </>
      ),
    },
    { key: 'date', label: 'Date', render: (c) => <span className="ui-nowrap">{c.dateLabel}</span>, mobile: 'line' },
    {
      key: 'place',
      label: 'Où il est',
      render: (c) =>
        c.pending ? (
          <>
            <Status kind="todo" label="À affecter" />
            <span className="ui-bk-under">{c.placeName}</span>
          </>
        ) : (
          <>
            <Code>{c.place}</Code> {c.placeName}
          </>
        ),
    },
    { key: 'cents', label: 'Montant', align: 'right', mobile: 'aside', render: (c) => <Money cents={c.cents} /> },
    {
      key: 'action',
      label: 'Solder',
      hideLabel: true,
      render: (c) =>
        c.refusal ? (
          <span className="ui-small ui-muted">{c.refusal}</span>
        ) : (
          <ActionButton href={c.settleUrl} small icon="check" confirm={{ title: `Solder ${formatCents(Math.abs(item.openCents))} avec ce mouvement ?`, text: confirmText(c, account, year), confirmLabel: 'Solder' }}>
            Solder avec ce mouvement
          </ActionButton>
        ),
    },
  ]
  return (
    <>
      <Table caption={`Mouvements du même montant que ${item.label}`} columns={columns} rows={item.candidates} rowKey={(c) => c.key} />
      {item.candidateCount > item.candidates.length && <p className="ui-hint">{`Les ${item.candidates.length} premiers mouvements sur ${item.candidateCount} : ce montant revient souvent, regarde bien le nom.`}</p>}
    </>
  )
}

function Open({ item, account, year }: { item: OpenItem; account: Account; year: string }) {
  const none = account.settledBy === 'reversal' ? 'Payé l’année d’avant, aucun mouvement ne viendra : passe son extourne.' : `Aucun mouvement de ce montant en ${year}, ni en banque ni dans les factures d’achat.`
  return (
    <section className="ui-carried" aria-label={item.label}>
      <div className="ui-carried-h">
        <div>
          <strong>{item.label}</strong>
          <span className="ui-bk-under">{[item.thirdParty, item.dateLabel, item.reference].filter(Boolean).join(' · ')}</span>
        </div>
        <div className="ui-carried-n">
          <Amount cents={item.openCents} detail={openDetail(item)} strong />
          {item.openCents !== item.cents && (
            <span className="ui-bk-under">
              sur <Amount cents={item.cents} detail={entryDetail(item)} />
            </span>
          )}
        </div>
      </div>
      {item.candidates.length > 0 ? <Candidates item={item} account={account} year={year} /> : <p className="ui-small ui-muted">{none}</p>}
      {item.manualUrl && (
        <div>
          <Button small variant="ghost" href={item.manualUrl}>
            {account.settledBy === 'reversal' ? 'Passer l’extourne' : 'Solder par une opération diverse'}
          </Button>
        </div>
      )}
    </section>
  )
}

function Settled({ items }: { items: Item[] }) {
  const columns: Column<Item>[] = [
    {
      key: 'label',
      label: 'Montant reporté',
      mobile: 'title',
      render: (item) => (
        <>
          {item.label}
          <span className="ui-bk-under">{[item.thirdParty, item.dateLabel, item.reference].filter(Boolean).join(' · ')}</span>
        </>
      ),
    },
    {
      key: 'by',
      label: 'Soldé par',
      render: (item) => item.settlements.map((s, index) => <div key={index}>{`${s.label}, ${s.dateLabel}`}</div>),
    },
    { key: 'cents', label: 'Montant', align: 'right', mobile: 'aside', render: (item) => <Amount cents={item.cents} detail={settledDetail(item)} /> },
  ]
  return (
    <Disclosure summary="Déjà soldés" count={items.length}>
      <Table columns={columns} rows={items} rowKey={(item) => item.id} />
    </Disclosure>
  )
}

export default function Index({ guide, entities, years, year, accounts }: Props) {
  const open = accounts.flatMap((account) => account.openItems)
  const found = open.filter((item) => item.candidates.some((c) => !c.refusal)).length
  const settled = accounts.reduce((total, account) => total + account.settledItems.length, 0)

  return (
    <>
      <Head title="Montants reportés" />
      <PageHeader dense title="Montants reportés" phrase={year ? `Ce que ${Number(year.label) - 1} a laissé en attente, et ce qui le solde en ${year.label}.` : 'Ce que l’année d’avant a laissé en attente.'} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-tags">
          <Segmented label="Structure" items={entities} />
          {years.length > 0 && <Segmented label="Exercice" items={years} />}
        </div>
        {!year && <Empty title="Aucun exercice">Cette structure n’a pas encore d’exercice comptable.</Empty>}
        {year?.closed && <Notice>L’exercice {year.label} est clôturé : cette page se lit, plus rien ne s’y solde.</Notice>}
        {year && accounts.length === 0 && <Empty title={`Rien de reporté sur ${year.label}`}>Aucun montant sur les comptes 404 et 490 à 493 à l’ouverture.</Empty>}
        {year && accounts.length > 0 && (
          <Stats label="En résumé">
            <Stat label="Encore ouverts" value={open.length} />
            {!year.closed && <Stat label="Avec un mouvement du même montant" value={found} />}
            <Stat label="Déjà soldés" value={settled} />
          </Stats>
        )}
        {year &&
          accounts.map((account) => (
            <Card key={account.id} title={`${account.code} ${account.name}`} sub={WAITING[account.settledBy]} badge={account.openItems.length === 0 ? <Status kind="ok" label="Soldé" /> : undefined}>
              <div className="ui-stack">
                <p className="ui-body">
                  Reporté : <Amount cents={account.carriedCents} detail={itemsDetail('Reporté', account, (item) => item.cents)} /> · encore ouvert :{' '}
                  <Amount cents={account.openCents} detail={itemsDetail('Encore ouvert', account, (item) => item.openCents)} strong /> · <a href={account.ledgerUrl}>grand livre</a>
                </p>
                {account.inactive && account.openItems.length > 0 && !year.closed && <Notice tone="todo">Ce compte est désactivé : réactive-le dans le plan comptable pour pouvoir le solder.</Notice>}
                {account.openItems.map((item) => (
                  <Open key={item.id} item={item} account={account} year={year.label} />
                ))}
                {account.settledItems.length > 0 && <Settled items={account.settledItems} />}
              </div>
            </Card>
          ))}
      </div>
    </>
  )
}
