// UN ARTICLE du catalogue : son prix en vigueur, un nouveau palier, et tous les
// paliers passés. Rendu par `Finance::CatalogController#show`.
import { Head } from '@inertiajs/react'

import { ChannelBadge, MarginRate, Price } from '../../../components/catalog/Amounts'
import { PriceForm, type Margins } from '../../../components/catalog/PriceForm'
import type { CatalogItem, PriceTier } from '../../../components/catalog/types'
import { ActionButton, Button, Empty, PageHeader, Stat, Stats, Status, Table, type SelectOption } from '../../../components/ui'

export type Props = {
  item: CatalogItem & { unit: string; craft: boolean; supplier: string | null; consignor: { name: string; commission: number; url: string } | null }
  prices: PriceTier[]
  suppliers: SelectOption[]
  supplierId: string
  today: string
  margins: Margins
  urls: { index: string; show: string; edit: string; prices: string; suggest: string; rates: string }
}

export default function Show({ item, prices, suppliers, supplierId, today, margins, urls }: Props) {
  const facts = [item.category, `à la ${item.unit}`.replace(/^à la (kg|litre|jour)$/, 'au $1'), item.supplier && `chez ${item.supplier}`]
  return (
    <>
      <Head title={item.name} />
      <PageHeader
        crumbs={[{ label: 'Catalogue', href: urls.index }, { label: item.name }]}
        title={item.name}
        tags={
          <>
            <ChannelBadge channel={item.channel} label={item.channelLabel} />
            {!item.active && <Status kind="off" label="Inactif" />}
          </>
        }
        intro={
          <p>
            {facts.filter(Boolean).join(', ').replace(/^./, (letter) => letter.toUpperCase())}
            {item.consignor && (
              <>
                {', par '}
                <a href={item.consignor.url}>{item.consignor.name}</a> (commission {item.consignor.commission} %)
              </>
            )}
            .
          </p>
        }
        actions={
          <>
            <ActionButton
              variant="ghost"
              icon="trash"
              href={urls.show}
              method="delete"
              confirm={{
                title: `Retirer « ${item.name} » du catalogue ?`,
                text: 'Les écritures passées gardent leur libellé et leur prix.',
                confirmLabel: 'Retirer',
                danger: true,
              }}
            >
              Retirer
            </ActionButton>
            <Button icon="pencil" href={urls.edit}>
              Modifier
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <Stats label="Le prix en vigueur">
          <Stat label="Prix sourcier" value={<Price cents={item.memberCents} />} sub={item.period ?? 'Aucun palier en vigueur'} />
          <Stat label="Prix public" value={<Price cents={item.publicCents} />} />
          <Stat label="Prix d’achat" value={<Price cents={item.purchaseCents} />} />
          <Stat label="Marge" value={<MarginRate margin={item.margin} />} sub={item.margin?.hint} />
        </Stats>
        <section className="ui-card ui-ma-card" aria-labelledby="nouveau-palier">
          <header className="ui-ma-h">
            <div>
              <h2 id="nouveau-palier">Nouveau palier de prix</h2>
              <p>
                Un prix vaut à partir d’une date : les paliers passés ne bougent pas. Les marges se règlent dans les <a href={urls.rates}>Tarifs</a>.
              </p>
            </div>
          </header>
          <PriceForm url={urls.prices} suggestUrl={urls.suggest} suppliers={suppliers} supplierId={supplierId} today={today} margins={margins} craft={item.craft} />
        </section>
        <section className="ui-card ui-ma-card" aria-labelledby="paliers">
          <header className="ui-ma-h">
            <div>
              <h2 id="paliers">Historique des paliers</h2>
            </div>
          </header>
          <div className="ui-list-card">
            <Table
              caption="Les paliers de prix"
              rows={prices}
              rowKey={(price) => price.id}
              empty={<Empty title="Aucun palier">Cet article n’a pas encore de prix.</Empty>}
              columns={[
                {
                  key: 'period',
                  label: 'Période',
                  render: (price) => (
                    <>
                      <span className="ui-ma-one">{price.period}</span>
                      {price.note && <small className="ui-xp-sub">{price.note}</small>}
                      {price.current && (
                        <div>
                          <Status kind="ok" label="En vigueur" />
                        </div>
                      )}
                    </>
                  ),
                },
                { key: 'supplier', label: 'Fournisseur', render: (price) => price.supplier ?? '—' },
                { key: 'purchase', label: 'Achat', align: 'right', render: (price) => <Price cents={price.purchaseCents} /> },
                // L'ancien prix de référence du cellier : plus saisi, seulement relu.
                ...(prices.some((price) => price.referenceCents !== null)
                  ? [{ key: 'reference', label: 'Référence', align: 'right' as const, render: (price: PriceTier) => <Price cents={price.referenceCents} /> }]
                  : []),
                { key: 'member', label: 'Sourcier', align: 'right', mobile: 'aside', render: (price) => <Price cents={price.memberCents} strong /> },
                { key: 'public', label: 'Public', align: 'right', render: (price) => <Price cents={price.publicCents} /> },
                { key: 'margin', label: 'Marge', align: 'right', render: (price) => <MarginRate margin={price.margin} /> },
                {
                  key: 'delete',
                  label: 'Supprimer',
                  align: 'right',
                  actions: true,
                  render: (price) => (
                    <ActionButton
                      icon="trash"
                      iconOnly
                      small
                      href={price.url}
                      method="delete"
                      confirm={{ title: 'Supprimer ce palier ?', text: 'Le dernier palier restant redevient celui en vigueur.', confirmLabel: 'Supprimer', danger: true }}
                    >
                      Supprimer ce palier
                    </ActionButton>
                  ),
                },
              ]}
            />
          </div>
        </section>
      </div>
    </>
  )
}
