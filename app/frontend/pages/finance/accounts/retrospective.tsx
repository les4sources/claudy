// LECTURE DU COMPTE : un compte lu par la personne dont c'est le compte. Où
// part l'argent, à quel rythme, ce qui revient le plus.
// Rendu par `Finance::AccountsController#retrospective` (`MemberAccounts::ReadingProps`).
import { Head } from '@inertiajs/react'

import { MonthBars, type MonthBar } from '../../../components/accounts/MonthBars'
import { OutstandingCard } from '../../../components/accounts/OutstandingCard'
import type { Outstanding } from '../../../components/accounts/types'
import { Card, Empty, Money, PageHeader, Segmented, Stat, Stats, type Segment } from '../../../components/ui'

export type Props = {
  account: { name: string; code: string; url: string }
  span: string
  periods: Segment[]
  any: boolean
  spentCents: number
  averageCents: number
  settledCents: number
  months: MonthBar[]
  channels: { label: string; color: string; amountCents: number; share: number }[]
  items: { name: string; quantity: string | null; amountCents: number }[]
  settlements: { id: number; label: string; date: string; amountCents: number }[]
  outstanding: Outstanding
}

export default function Retrospective(props: Props) {
  const { account, span, periods, any, outstanding } = props
  return (
    <>
      <Head title={`${account.name} : lecture du compte`} />
      <PageHeader
        crumbs={[{ label: account.name, href: account.url }, { label: 'Lecture du compte' }]}
        title="Lecture du compte"
        phrase={`${account.name}, de ${span}.`}
      />
      <div className="ui-stack">
        <Segmented label="Période" items={periods} />
        {any ? <Reading {...props} /> : <Empty title="Aucun mouvement sur cette période">Le compte existe, il est simplement resté à l’arrêt.</Empty>}
        <OutstandingCard outstanding={outstanding} code={account.code} />
      </div>
    </>
  )
}

function Reading({ spentCents, averageCents, settledCents, months, channels, items, settlements }: Props) {
  const best = Math.max(1, ...items.map((item) => item.amountCents))
  return (
    <>
      <Stats label="La période en chiffres">
        <Stat label="Consommé" value={<Money cents={spentCents} />} />
        <Stat label="Par mois, en moyenne" value={<Money cents={averageCents} />} />
        <Stat label="Réglé" value={<Money cents={settledCents} />} />
      </Stats>
      <Card title="Le rythme des mois">
        <MonthBars months={months} averageCents={averageCents} />
      </Card>
      <div className="ui-ma-cols">
        <Card title="Où part l’argent">
          <div className="ui-ma-split" aria-hidden="true">
            {channels.map((channel) => (
              <i key={channel.label} style={{ flex: channel.share, background: channel.color }} />
            ))}
          </div>
          <ul className="ui-ma-list">
            {channels.map((channel) => (
              <li key={channel.label}>
                <span>
                  <i className="ui-swatch" style={{ background: channel.color }} aria-hidden="true" />
                  {channel.label}
                </span>
                <small>{Math.round(channel.share)} %</small>
                <Money cents={channel.amountCents} />
              </li>
            ))}
          </ul>
        </Card>
        {items.length > 0 && (
          <Card title="Ce qui revient le plus" sub="Les articles du bar et de l’épicerie, sur la période.">
            <ul className="ui-ma-list is-items">
              {items.map((item) => (
                <li key={item.name}>
                  <i style={{ width: `${(item.amountCents / best) * 100}%` }} aria-hidden="true" />
                  <span>{item.name}</span>
                  {item.quantity && <small>× {item.quantity}</small>}
                  <Money cents={item.amountCents} />
                </li>
              ))}
            </ul>
          </Card>
        )}
        {settlements.length > 0 && (
          <Card title="Mes règlements">
            <ul className="ui-ma-list">
              {settlements.map((settlement) => (
                <li key={settlement.id}>
                  <span>{settlement.label}</span>
                  <small>{settlement.date}</small>
                  <Money cents={settlement.amountCents} />
                </li>
              ))}
            </ul>
          </Card>
        )}
      </div>
    </>
  )
}
