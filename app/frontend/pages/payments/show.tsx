// Un paiement : son lien de paiement en ligne tant qu'il attend, ce qu'il
// règle, ses références Stripe.
// Rendu par `PaymentsController#show` (`Payments::PageProps`).
import { Head } from '@inertiajs/react'

import { PaymentSource } from '../../components/payments/PaymentSource'
import type { Payment } from '../../components/payments/types'
import { Button, Card, Code, CopyButton, Facts, Money, Notice, PageHeader, Status, StayModal } from '../../components/ui'
import { formatCents } from '../../utils/money'

export type Props = {
  payment: Payment & { createdOn: string; payUrl: string | null; stripeSessionId: string | null; stripePaymentId: string | null }
  urls: { index: string }
}

export default function Show({ payment, urls }: Props) {
  const { source, status } = payment
  const title = `Paiement de ${formatCents(payment.amountCents)}`
  return (
    <StayModal>
      <Head title={title} />
      <PageHeader
        title={title}
        crumbs={[{ label: 'Paiements', href: urls.index }, { label: source.name }]}
        tags={status && <Status {...status} />}
      />
      <div className="ui-stack">
        {payment.payUrl && (
          <Notice
            title="Il attend d’être payé en ligne"
            action={
              <>
                <CopyButton text={payment.payUrl} label="Copier le lien" />
                <Button small href={payment.payUrl} external icon="external">
                  Page de paiement
                </Button>
              </>
            }
          >
            Envoie ce lien à la personne : <Code>{payment.payUrl}</Code>
          </Notice>
        )}
        <Card title="Le paiement">
          <Facts
            items={[
              { label: 'Montant', value: <Money cents={payment.amountCents} /> },
              { label: 'Moyen', value: payment.method },
              { label: 'Date', value: payment.date ?? 'Date non disponible' },
              { label: 'Encodé le', value: payment.createdOn },
              {
                label: source.type,
                value: (
                  <>
                    <PaymentSource source={source} />
                    {source.dates && <small className="ui-xp-sub">{source.dates}</small>}
                    {source.status && <Status {...source.status} />}
                  </>
                ),
              },
              ...(payment.stripeSessionId ? [{ label: 'Session Stripe', value: <Code>{payment.stripeSessionId}</Code> }] : []),
              ...(payment.stripePaymentId ? [{ label: 'Paiement Stripe', value: <Code>{payment.stripePaymentId}</Code> }] : []),
            ]}
          />
        </Card>
      </div>
    </StayModal>
  )
}
