// La fiche d'un bon cadeau : ce qu'il vaut encore, qui l'a acheté, à quoi il a
// servi. Rendu par `GiftVouchersController#show` (`GiftVouchers::PageProps`).
import { Head } from '@inertiajs/react'

import { ActionButton, Button, Card, Code, Empty, Facts, Money, OPEN_STAY, PageHeader, Row, Rows, Status, StayModal, type Fact } from '../../components/ui'
import type { Voucher } from './index'

export type Props = {
  voucher: Voucher & {
    paymentMethod: string
    paidOn: string | null
    recipientEmail: string | null
    delivery: string | null
    message: string | null
    notes: string | null
    stripeId: string | null
  }
  validityYears: number
  redemptions: { id: number; date: string; target: string; amount: string; stay: boolean; url: string }[]
  urls: { index: string; destroy: string; print: string | null; markPaid: string | null }
}

export default function Show({ voucher, validityYears, redemptions, urls }: Props) {
  const facts: (Fact | false)[] = [
    { label: 'Acheté par', value: <Person name={voucher.buyer.name} email={voucher.buyer.email} /> },
    { label: 'Pour', value: voucher.recipient || voucher.recipientEmail ? <Person name={voucher.recipient} email={voucher.recipientEmail} /> : 'Pas précisé' },
    voucher.delivery !== null && { label: 'Envoi à la personne', value: voucher.delivery },
    { label: 'Vente', value: `${voucher.online ? 'En ligne' : 'À l’accueil'}, le ${voucher.soldOn}` },
    { label: 'Payé en', value: voucher.paymentMethod },
    { label: 'Encaissé le', value: voucher.paidOn ?? 'Pas encore' },
    { label: 'Valable jusqu’au', value: voucher.expiresOn ?? `Dès le paiement, pour ${validityYears} ans` },
    voucher.message !== null && { label: 'Petit mot', value: <span className="ui-gv-msg">{voucher.message}</span> },
    voucher.notes !== null && { label: 'Note interne', value: voucher.notes },
    voucher.stripeId !== null && { label: 'Stripe', value: <Code>{voucher.stripeId}</Code> },
  ]
  return (
    <StayModal>
      <Head title={`Bon ${voucher.code}`} />
      <PageHeader
        crumbs={[{ label: 'Bons cadeaux', href: urls.index }, { label: voucher.code }]}
        title={`Bon ${voucher.code}`}
        tags={<Status {...voucher.status} />}
        phrase={
          voucher.balanceCents === null ? (
            <Money cents={voucher.amountCents} />
          ) : (
            <>
              Il reste <Money cents={voucher.balanceCents} /> sur <Money cents={voucher.amountCents} />.
            </>
          )
        }
        actions={
          <>
            {urls.print && (
              <Button icon="external" href={urls.print} external>
                Voir le bon
              </Button>
            )}
            {urls.markPaid && (
              <ActionButton
                variant="primary"
                icon="check"
                href={urls.markPaid}
                method="patch"
                confirm={{ title: 'Le virement est arrivé ?', text: `Le bon devient valable et part par email à ${voucher.buyer.email}.`, confirmLabel: 'Oui, il est payé' }}
              >
                Virement reçu
              </ActionButton>
            )}
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.destroy}
              method="delete"
              confirm={{ title: `Annuler le bon ${voucher.code} ?`, text: 'Son code ne vaudra plus rien.', confirmLabel: 'Annuler le bon', cancelLabel: 'Garder le bon', danger: true }}
            >
              Annuler le bon
            </ActionButton>
          </>
        }
      />
      <div className="ui-xp-cols">
        <Card title="Le bon">
          <Facts items={facts.filter((fact): fact is Fact => fact !== false)} />
        </Card>
        <Card title="Utilisations" badge={redemptions.length || undefined}>
          {redemptions.length === 0 && <Empty title="Pas encore utilisé">On l’utilise depuis la fiche d’un séjour ou d’un pack de coworking.</Empty>}
          <Rows>
            {redemptions.map((redemption) => (
              <Row
                key={redemption.id}
                title={redemption.target}
                href={redemption.url}
                link={redemption.stay ? OPEN_STAY : undefined}
                sub={[redemption.date]}
                aside={<b>{redemption.amount}</b>}
              />
            ))}
          </Rows>
        </Card>
      </div>
    </StayModal>
  )
}

function Person({ name, email }: { name: string | null; email: string | null }) {
  return (
    <>
      {name}
      {name && email && <br />}
      {email && <a href={`mailto:${email}`}>{email}</a>}
    </>
  )
}
