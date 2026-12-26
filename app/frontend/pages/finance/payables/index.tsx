// À PAYER : l'écran du mercredi matin devant la banque. Qu'est-ce que je vire, à
// qui, sur quel compte, avec quelle communication. Rendu par
// `Finance::PayablesController#index`.
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PayableLine, type Payable } from '../../../components/finance/PayableLine'
import { SepaForm, type Sepa } from '../../../components/finance/SepaForm'
import { WaitingInvoices, type Waiting } from '../../../components/finance/WaitingInvoices'
import { Button, Card, Empty, Notice, PageHeader, Segmented, Stat, Stats, type Segment } from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { plural } from '../../../utils/plural'

type Expected = { id: number; title: string; entity: string; due: string; daysLate: number; urls: { show: string; encode: string } }

export type Props = {
  guide: GuideProps
  entities: Segment[]
  entityName: string | null
  totals: { cents: number; count: number; overdueCents: number; overdueCount: number; withoutIban: number }
  rows: Payable[]
  sepa: Sepa | null
  expected: Expected[]
  notReady: { cents: number; rows: Waiting[] }
  unencoded: { cents: number; rows: Waiting[] }
  urls: { purchases: string; unallocated: string; inbox: string; cashAccounts: string }
}

export default function Index({ guide, entities, entityName, totals, rows, sepa, expected, notReady, unencoded, urls }: Props) {
  const [picked, setPicked] = useState<string[]>([])
  // Une dette soldée entre-temps n'est plus dans la file : elle ne compte plus.
  const payable = rows.filter((row) => !row.problem)
  const chosen = payable.filter((row) => picked.includes(row.key))
  const toggle = (key: string) => setPicked((before) => (before.includes(key) ? before.filter((other) => other !== key) : [...before, key]))

  return (
    <>
      <Head title="À payer" />
      <PageHeader
        dense
        title="À payer"
        phrase="Ce qu’il y a à virer, à qui, sur quel compte et avec quelle communication."
        actions={
          <>
            <Button href={urls.purchases}>Achats</Button>
            <Button href={urls.unallocated}>À affecter</Button>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Segmented label="Structure" items={entities} />

        {rows.length === 0 ? (
          <Empty title={entityName ? `Rien à payer pour ${entityName}` : 'Rien à payer'}>
            Aucune facture validée n’attend son virement. Une facture arrive ici dès que son pôle l’a validée, ou directement quand aucune validation n’est demandée.
          </Empty>
        ) : (
          <>
            <Stats label="La file en chiffres">
              <Stat label="Total à payer" value={formatCents(totals.cents)} sub={plural(totals.count, 'ligne')} />
              <Stat label="En retard" value={formatCents(totals.overdueCents)} sub={plural(totals.overdueCount, 'échéance dépassée', 'échéances dépassées')} />
              <Stat label="Sans IBAN" value={totals.withoutIban} sub="Le virement ne peut pas partir sans compte" />
            </Stats>
            {sepa ? (
              <SepaForm
                sepa={sepa}
                keys={chosen.map((row) => row.key)}
                cents={chosen.reduce((sum, row) => sum + row.remainingCents, 0)}
                allChosen={payable.length > 0 && chosen.length === payable.length}
                onToggleAll={() => setPicked(chosen.length === payable.length ? [] : payable.map((row) => row.key))}
              />
            ) : entityName ? (
              <Notice tone="todo" title="Pas de fichier SEPA possible">
                {entityName} n’a pas de compte bancaire avec un IBAN valide. <a href={urls.cashAccounts}>Ajoute l’IBAN du compte</a>.
              </Notice>
            ) : (
              <p className="ui-hint">Pour préparer un fichier de virements SEPA à importer dans la banque en ligne, choisis d’abord une structure : un fichier par compte débiteur.</p>
            )}
            <section className="ui-bk-entries" aria-label="Les dettes à payer">
              {rows.map((row) => (
                <PayableLine key={row.key} row={row} onPick={sepa ? () => toggle(row.key) : undefined} picked={picked.includes(row.key)} />
              ))}
            </section>
          </>
        )}

        {expected.length > 0 && (
          <Card
            title="Paiements attendus"
            badge={expected.length}
            sub="La pièce n’est pas encore encodée, donc hors total. Encode la facture pour qu’elle rejoigne la file : payée, elle soldera l’échéance."
          >
            <div className="ui-bk-entries is-flat">
              {expected.map((deadline) => (
                <div className="ui-bk-entry" key={deadline.id}>
                  <div className="ui-bk-entry-m">
                    <a className="ui-bk-entry-t" href={deadline.urls.show}>
                      {deadline.title}
                    </a>
                    <span className={`ui-bk-entry-p${deadline.daysLate > 0 ? ' is-late' : ''}`}>
                      {deadline.entity} · échéance le {deadline.due}
                      {deadline.daysLate > 0 && `, en retard de ${deadline.daysLate} j`}
                    </span>
                  </div>
                  <Button small href={deadline.urls.encode}>
                    Encoder la facture
                  </Button>
                </div>
              ))}
            </div>
          </Card>
        )}

        {notReady.rows.length > 0 && (
          <WaitingInvoices
            title="Factures pas encore prêtes à payer"
            cents={notReady.cents}
            rows={notReady.rows}
            sub="Hors total : une facture rejoint la file une fois ventilée, et validée par son pôle quand il le faut. Commence par celles dont l’échéance approche."
          />
        )}
        {unencoded.rows.length > 0 && (
          <WaitingInvoices
            title="Reçues par mail, pas encore encodées"
            cents={unencoded.cents}
            rows={unencoded.rows}
            sub={
              <>
                Hors total : elles attendent dans la <a href={urls.inbox}>boite de réception</a>. Encode d’abord celles dont l’échéance est passée.
              </>
            }
          />
        )}
      </div>
    </>
  )
}
