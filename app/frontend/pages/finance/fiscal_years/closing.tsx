// L'APERÇU D'UNE CLÔTURE : le résultat et son affectation, l'à-nouveau qui sera
// posé, ce qui bloque et ce qui mérite un regard. Rien n'est écrit avant
// « Clôturer ». Rendu par `Finance::FiscalYearsController#closing`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, Money, Notice, PageHeader, Segmented, Stat, Stats, Table, type Column, type Segment } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Account = { code: string; name: string }
type AppropriationLine = Account & { debitCents: number; creditCents: number; created: boolean }
type OpeningLine = Account & { thirdParties: number; cents: number }

export type Props = {
  guide: GuideProps
  year: { label: string; entityName: string; endsOn: string; entries: number }
  resultCents: number
  nextYear: { label: string; exists: boolean; hasOpening: boolean }
  blockers: string[]
  warnings: string[]
  opening: 'generate' | 'replace' | 'none'
  modes: Segment[]
  appropriation: AppropriationLine[]
  openingLines: OpeningLine[]
  openingCount: number
  openingDebitCents: number
  openingCreditCents: number
  urls: { index: string; close: string | null; annualAccounts: string }
}

export default function Closing({ guide, year, resultCents, nextYear, blockers, warnings, opening, modes, appropriation, openingLines, openingCount, openingDebitCents, openingCreditCents, urls }: Props) {
  const title = `Clôturer l’exercice ${year.label}`
  return (
    <>
      <Head title={title} />
      <PageHeader
        dense
        crumbs={[{ label: 'Exercices', href: urls.index }, { label: title }]}
        title={title}
        phrase={year.entityName}
        actions={
          <>
            <Button href={urls.annualAccounts}>Voir les comptes annuels</Button>
            {urls.close && (
              <ActionButton
                variant="primary"
                href={urls.close}
                data={{ opening }}
                confirm={{
                  title: `Clôturer l’exercice ${year.label} de ${year.entityName} ?`,
                  text: 'Ses écritures deviennent définitives : elles ne se corrigeront plus que par contre-passation.',
                  confirmLabel: 'Clôturer',
                }}
              >
                Clôturer l’exercice {year.label}
              </ActionButton>
            )}
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {blockers.length > 0 && (
          <Notice tone="no" title="La clôture est impossible pour l’instant">
            <Lines items={blockers} />
          </Notice>
        )}
        {warnings.length > 0 && (
          <Notice tone="todo" title="À regarder avant de clôturer">
            <Lines items={warnings} />
          </Notice>
        )}
        <Stats label="En résumé">
          <Stat label="Résultat de l’exercice" value={formatCents(resultCents)} sub={resultNote(resultCents)} />
          <Stat label="Écritures à verrouiller" value={year.entries} sub="Après la clôture, elles ne se corrigent plus que par contre-passation." />
          {opening === 'none' ? (
            <Stat label={`À-nouveau ${nextYear.label}`} value="Aucun" sub={`L’exercice ${nextYear.label} garde ses soldes d’ouverture actuels.`} />
          ) : (
            <Stat
              label={`À-nouveau ${nextYear.label}`}
              value={openingCount === 1 ? '1 ligne' : `${openingCount} lignes`}
              sub={nextYear.exists ? `Posé au premier jour de l’exercice ${nextYear.label}.` : `L’exercice ${nextYear.label} sera créé pour le recevoir.`}
            />
          )}
        </Stats>
        <Card title={`L’à-nouveau de ${nextYear.label}`}>
          <p className="ui-body">
            {nextYear.hasOpening
              ? `L’exercice ${nextYear.label} a déjà un à-nouveau (repris d’un bilan, par exemple). Choisis de le remplacer par celui que Claudy calcule, ou de le garder.`
              : 'Les soldes des comptes de bilan (classes 1 à 5), compte par compte et tiers par tiers, ouvrent l’exercice suivant.'}
          </p>
          <div className="ui-bk-tags ui-bk-mode">
            <Segmented label="Que faire de l’à-nouveau" items={modes} />
          </div>
          {openingLines.length > 0 && (
            <Table
              caption={`À-nouveau ${nextYear.label}, par compte`}
              columns={OPENING}
              rows={openingLines}
              rowKey={(line) => line.code}
              totals={{ label: 'Total', values: { debit: <Money cents={openingDebitCents} strong />, credit: <Money cents={openingCreditCents} strong /> } }}
            />
          )}
        </Card>
        {appropriation.length > 0 && (
          <Card title="Affectation du résultat" sub={`Au ${year.endsOn}`}>
            <Table caption="Affectation du résultat" columns={APPROPRIATION} rows={appropriation} rowKey={(line) => line.code} />
          </Card>
        )}
      </div>
    </>
  )
}

const resultNote = (cents: number) =>
  cents === 0 ? 'Rien à affecter.' : cents > 0 ? 'Bénéfice : il passe au résultat reporté (693 vers 140).' : 'Perte : elle passe au résultat reporté (140 vers 793).'

const Lines = ({ items }: { items: string[] }) => items.map((item) => <div key={item}>{item}</div>)

const AccountName = ({ code, name }: Account) => (
  <>
    <span className="ui-bk-code">{code}</span> {name}
  </>
)

// Une colonne vide se tait : une ligne est au débit ou au crédit.
const side = (cents: number) => (cents > 0 ? <Money cents={cents} /> : null)

const APPROPRIATION: Column<AppropriationLine>[] = [
  {
    key: 'account',
    label: 'Compte',
    render: (line) => (
      <>
        <AccountName {...line} />
        {line.created && <span className="ui-bk-under">créé à la clôture</span>}
      </>
    ),
  },
  { key: 'debit', label: 'Débit', align: 'right', render: (line) => side(line.debitCents) },
  { key: 'credit', label: 'Crédit', align: 'right', render: (line) => side(line.creditCents) },
]

const OPENING: Column<OpeningLine>[] = [
  { key: 'account', label: 'Compte', render: (line) => <AccountName {...line} /> },
  { key: 'thirdParties', label: 'Tiers', align: 'right', render: (line) => line.thirdParties || null },
  { key: 'debit', label: 'Débit', align: 'right', render: (line) => side(line.cents) },
  { key: 'credit', label: 'Crédit', align: 'right', render: (line) => side(-line.cents) },
]
