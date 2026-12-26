import { Link } from '@inertiajs/react'

import { Table } from '../ui'
import { ChannelBadge, MarginRate, Price } from './Amounts'
import type { CatalogItem } from './types'

export function ItemsTable({ caption, items }: { caption: string; items: CatalogItem[] }) {
  return (
    <Table
      caption={caption}
      rows={items}
      rowKey={(item) => item.id}
      columns={[
        {
          key: 'name',
          label: 'Article',
          render: (item) => (
            <>
              <Link className="ui-row-t" href={item.url}>
                {item.name}
              </Link>
              {(item.category || item.consignorName) && (
                <small className="ui-xp-sub">{[item.category, item.consignorName].filter(Boolean).join(' · ')}</small>
              )}
            </>
          ),
        },
        { key: 'channel', label: 'Canal', mobile: 'bare', render: (item) => <ChannelBadge channel={item.channel} label={item.channelLabel} /> },
        { key: 'purchase', label: 'Achat', align: 'right', render: (item) => <Price cents={item.purchaseCents} /> },
        { key: 'member', label: 'Sourcier', align: 'right', mobile: 'aside', render: (item) => <Price cents={item.memberCents} strong /> },
        { key: 'public', label: 'Public', align: 'right', render: (item) => <Price cents={item.publicCents} /> },
        { key: 'margin', label: 'Marge', align: 'right', render: (item) => <MarginRate margin={item.margin} /> },
        {
          key: 'period',
          label: 'Palier en vigueur',
          mobile: 'hide',
          render: (item) => <span className="ui-small">{item.period ?? 'Aucun palier'}</span>,
        },
      ]}
    />
  )
}
