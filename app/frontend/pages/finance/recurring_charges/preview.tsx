// L'APERÇU D'UN MOIS : ce qui serait créé, ce qui l'est déjà, ce qui est ignoré
// et pourquoi. Rien n'est écrit avant le bouton. Rendu par
// `Finance::RecurringChargesController#preview`.
import { Head, Link } from '@inertiajs/react'

import { ActionButton, Disclosure, Empty, Money, Notice, PageHeader, Table } from '../../../components/ui'

type MonthLink = { label: string; url: string }

export type Props = {
  month: string
  created: { key: number; account: string | null; label: string; basis: string; amountCents: number }[]
  totalCents: number
  existing: { key: number; label: string; account: string | null }[]
  skipped: { key: number; label: string; reason: string }[]
  previous: MonthLink
  next: MonthLink
  urls: { index: string; generate: string }
}

export default function Preview({ month, created, totalCents, existing, skipped, previous, next, urls }: Props) {
  const many = created.length > 1 ? 's' : ''
  const nothing = existing.length === 0 && skipped.length === 0 ? 'Aucune charge récurrente n’est active sur ce mois.' : 'Tout ce qui pouvait l’être est déjà généré.'
  return (
    <>
      <Head title={`Charges de ${month}`} />
      <PageHeader
        crumbs={[{ label: 'Charges récurrentes', href: urls.index }, { label: 'Aperçu' }]}
        title={`Charges de ${month}`}
        phrase={created.length > 0 ? 'Rien n’est encore écrit.' : undefined}
        actions={
          <>
            <Link className="ui-btn ui-btn-g" href={previous.url}>
              ‹ {previous.label}
            </Link>
            <Link className="ui-btn ui-btn-g" href={next.url}>
              {next.label} ›
            </Link>
            {created.length > 0 && (
              <ActionButton variant="primary" icon="check" href={urls.generate}>
                {`Générer ${created.length} écriture${many}`}
              </ActionButton>
            )}
          </>
        }
      />
      <div className="ui-stack">
        {skipped.length > 0 && (
          <Notice tone="todo" title={`${skipped.length} charge${skipped.length > 1 ? 's' : ''} ignorée${skipped.length > 1 ? 's' : ''}`}>
            <ul>
              {skipped.map((line) => (
                <li key={line.key}>
                  <b>{line.label}</b> : {line.reason}
                </li>
              ))}
            </ul>
          </Notice>
        )}
        <section className="ui-card ui-list-card" aria-label="À créer">
          <Table
            caption={`Les écritures à créer pour ${month}`}
            rows={created}
            rowKey={(line) => line.key}
            empty={<Empty title="Rien de neuf à créer">{nothing}</Empty>}
            columns={[
              { key: 'account', label: 'Compte', render: (line) => <span className="ui-ma-one">{line.account}</span> },
              { key: 'label', label: 'Libellé', mobile: 'bare', render: (line) => line.label },
              { key: 'basis', label: 'Base', mobile: 'hide', render: (line) => line.basis },
              { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.amountCents} /> },
            ]}
            totals={{ label: `${created.length} écriture${many}`, values: { amount: <Money cents={totalCents} strong /> } }}
          />
        </section>
        {existing.length > 0 && (
          <Disclosure summary="Déjà générées" count={existing.length} open={created.length === 0}>
            <ul className="ui-rc-done">
              {existing.map((line) => (
                <li key={line.key}>
                  {line.label}
                  <span className="ui-muted">{line.account}</span>
                </li>
              ))}
            </ul>
          </Disclosure>
        )}
      </div>
    </>
  )
}
