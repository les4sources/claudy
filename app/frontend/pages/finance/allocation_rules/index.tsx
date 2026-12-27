// LES RÈGLES D'AFFECTATION : elles proposent, elles ne décident jamais. Rendu
// par `Finance::AllocationRulesController#index`.
import { Head, Link } from '@inertiajs/react'
import { useState } from 'react'

import { OrderButtons } from '../../../components/finance/OrderButtons'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Card, Empty, Notice, PageHeader, SearchableSelect, Status, Table, TextField, type Column } from '../../../components/ui'

type Rule = {
  id: number
  label: string
  active: boolean
  criteria: string[]
  generalAccount: string
  teamName: string | null
  confidence: number
  acceptedCount: number
  rejectedCount: number
  // La confiance de chacune de ses propositions qui attendent.
  waiting: number[]
  urls: { edit: string; move: string }
}

export type Props = { guide: GuideProps; rules: Rule[]; pendingCount: number; urls: { new: string; queue: string; bulk: string } }

const suggestions = (count: number) => (count === 1 ? '1 proposition' : `${count} propositions`)

export default function Index({ guide, rules, pendingCount, urls }: Props) {
  return (
    <>
      <Head title="Règles d’affectation" />
      <PageHeader
        dense
        title="Règles d’affectation"
        phrase="Une règle propose, elle ne décide jamais. La première qui correspond gagne."
        actions={
          <Link className="ui-btn" href={urls.new}>
            Nouvelle règle
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {pendingCount > 0 && (
          <Notice
            tone="todo"
            action={
              <Button small href={urls.queue}>
                Les traiter
              </Button>
            }
          >
            {suggestions(pendingCount)} {pendingCount === 1 ? 'attend' : 'attendent'} ta réponse dans « À affecter ».
          </Notice>
        )}
        {rules.length === 0 ? (
          <Empty title="Aucune règle pour l’instant">Crée une règle quand tu affectes plusieurs fois la même chose à la main : Voo, l’assurance, le bar…</Empty>
        ) : (
          <>
            <section className="ui-card ui-list-card" aria-label="Les règles">
              <Table caption="Les règles d’affectation, dans leur ordre d’application" columns={columns(rules)} rows={rules} rowKey={(rule) => rule.id} />
            </section>
            <BulkAccept rules={rules.filter((rule) => rule.active)} url={urls.bulk} />
          </>
        )}
      </div>
    </>
  )
}

// L'acceptation en masse, BORNÉE : une règle, un seuil, et le nombre de lignes
// touchées annoncé avant le clic. Il n'existe pas de « tout accepter ».
function BulkAccept({ rules, url }: { rules: Rule[]; url: string }) {
  const [ruleId, setRuleId] = useState('')
  const [confidence, setConfidence] = useState('80')
  const threshold = Math.min(100, Math.max(1, Number(confidence) || 0))
  const rule = rules.find((candidate) => String(candidate.id) === ruleId)
  const count = rule ? rule.waiting.filter((value) => value >= threshold).length : 0

  return (
    <Card title="Accepter en masse" sub="Une règle à la fois, au-dessus d’un seuil de confiance.">
      <div className="ui-bk-filters is-compact">
        <SearchableSelect
          label="Règle"
          clearable
          options={rules.map((candidate) => ({ value: candidate.id, label: candidate.label }))}
          value={ruleId}
          placeholder="Choisir une règle…"
          onChange={setRuleId}
        />
        <TextField label="Confiance minimum (%)" type="number" min={1} max={100} value={confidence} onChange={(event) => setConfidence(event.target.value)} />
        {count > 0 && (
          <ActionButton
            variant="primary"
            href={url}
            data={{ allocation_rule_id: ruleId, confidence: threshold }}
            confirm={{ title: `Accepter ${suggestions(count)} ?`, text: `Toutes celles de « ${rule?.label} » à ${threshold} % ou plus. Leurs lignes seront affectées et comptabilisées.`, confirmLabel: 'Accepter' }}
          >
            {`Accepter ${suggestions(count)}`}
          </ActionButton>
        )}
      </div>
      <p className="ui-hint" role="status">
        {rule && count === 0 && 'Aucune proposition de cette règle n’attend à ce seuil.'}
      </p>
    </Card>
  )
}

const columns = (rules: Rule[]): Column<Rule>[] => [
  {
    key: 'label',
    label: 'Règle',
    render: (rule) => (
      <>
        <Link className="ui-row-t" href={rule.urls.edit}>
          {rule.label}
        </Link>
        <span className="ui-bk-under">{rule.criteria.join(' · ')}</span>
        {!rule.active && <Status kind="off" label="Inactive" />}
      </>
    ),
  },
  {
    key: 'proposes',
    label: 'Propose',
    render: (rule) => (
      <>
        {rule.generalAccount}
        {rule.teamName && <span className="ui-bk-under">{rule.teamName}</span>}
      </>
    ),
  },
  { key: 'confidence', label: 'Confiance', align: 'right', render: (rule) => `${rule.confidence} %` },
  { key: 'accepted', label: 'Acceptées', align: 'right', render: (rule) => rule.acceptedCount },
  { key: 'rejected', label: 'Refusées', align: 'right', render: (rule) => rule.rejectedCount },
  {
    key: 'order',
    label: 'Ordre',
    render: (rule) => <OrderButtons name={rule.label} href={rule.urls.move} first={rule.id === rules[0].id} last={rule.id === rules[rules.length - 1].id} />,
  },
]
