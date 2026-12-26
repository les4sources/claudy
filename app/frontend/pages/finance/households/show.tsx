// UN MÉNAGE : qui le compose, depuis quand, et ses comptes. Rendu par
// `Finance::HouseholdsController#show` (`Households::PageProps`).
import { Head, Link } from '@inertiajs/react'

import { Balance } from '../../../components/accounts/Balance'
import type { Household } from '../../../components/accounts/HouseholdForm'
import { Button, Card, Code, Empty, Facts, PageHeader, Row, Rows, type Fact } from '../../../components/ui'

export type Props = {
  household: Household & { notes: string | null }
  members: { id: number; name: string; kind: string; startedOn: string | null; endedOn: string | null }[]
  accounts: { id: number; name: string; code: string; balanceCents: number; url: string }[]
  urls: { index: string; accounts: string; edit: string; newAccount: string }
}

const count = (number: number, word: string) => `${number} ${word}${number > 1 ? 's' : ''}`

export default function Show({ household, members, accounts, urls }: Props) {
  const facts: (Fact | false)[] = [
    { label: 'Type', value: household.kind },
    { label: 'Arrivée', value: household.movedInOn },
    household.movedOutOn !== null && { label: 'Départ', value: household.movedOutOn },
    household.notes !== null && { label: 'Notes', value: <span className="ui-ma-notes">{household.notes}</span> },
  ]
  return (
    <>
      <Head title={household.name} />
      <PageHeader
        crumbs={[{ label: 'Comptes courants', href: urls.accounts }, { label: 'Ménages', href: urls.index }, { label: household.name }]}
        title={household.name}
        phrase={`Aujourd’hui : ${count(household.adults, 'adulte')} et ${count(household.children, 'enfant')}.`}
        actions={
          <Button icon="pencil" href={urls.edit}>
            Modifier
          </Button>
        }
      />
      <div className="ui-stack">
        <div className="ui-ma-cols">
          <Card title="Composition" badge={members.length || undefined}>
            {members.length === 0 ? (
              <Empty>Personne pour l’instant : ajoute les membres en modifiant le ménage.</Empty>
            ) : (
              <Rows>
                {members.map((member) => (
                  <Row key={member.id} icon="users" title={member.name} sub={[member.kind, presence(member)]} />
                ))}
              </Rows>
            )}
          </Card>
          <Card title="Comptes" badge={accounts.length || undefined}>
            {accounts.length === 0 ? (
              <Empty>
                Aucun compte rattaché. <Link href={urls.newAccount}>Créer le compte de ce ménage</Link>
              </Empty>
            ) : (
              <Rows>
                {accounts.map((account) => (
                  <Row
                    key={account.id}
                    icon="wallet"
                    title={account.name}
                    href={account.url}
                    sub={[<Code key="code">{account.code}</Code>]}
                    aside={<Balance cents={account.balanceCents} />}
                  />
                ))}
              </Rows>
            )}
          </Card>
        </div>
        <Card title="Le ménage">
          <Facts items={facts.filter((fact): fact is Fact => Boolean(fact))} />
        </Card>
      </div>
    </>
  )
}

function presence({ startedOn, endedOn }: Props['members'][number]) {
  if (startedOn && endedOn) return `Du ${startedOn} au ${endedOn}`
  return startedOn ? `Depuis le ${startedOn}` : null
}
