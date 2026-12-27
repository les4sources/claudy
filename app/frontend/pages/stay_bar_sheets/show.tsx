// LA FEUILLE DE BAR d'un groupe : la photo de la feuille rendue d'un côté, les
// articles du bar de l'autre, et on recopie. Les montants affichés pendant la
// saisie sont un aperçu : Rails les recalcule.
// Rendu par `StayBarSheetsController#show` (`Stays::BarSheetProps`).
import { Head, router, useForm } from '@inertiajs/react'
import { useMemo, useState, type FormEvent } from 'react'

import { ActionButton, Button, Card, Empty, FileField, FormActions, Icon, Money, PageHeader, Table, UnsavedGuard } from '../../components/ui'
import { fold } from '../../utils/fold'
import { formatCents } from '../../utils/money'
import { keepScroll } from '../../utils/visits'

type Item = { id: number; name: string; category: string; unitCents: number | null; quantity: string; memberPrice: boolean }

export type Props = {
  stay: { id: number; name: string; dates: string; url: string }
  pricedOn: string
  imposed: boolean
  items: Item[]
  photos: { id: number; url: string; name: string; addedOn: string; removeUrl: string }[]
  urls: { index: string; submit: string; photos: string; catalog: string | null }
}

const count = (text: string) => Math.max(0, Math.round(Number(text) || 0))

export default function Show({ stay, pricedOn, imposed, items, photos, urls }: Props) {
  return (
    <>
      <Head title={`Feuille de bar, ${stay.name}`} />
      <PageHeader
        crumbs={[{ label: 'Séjours', href: urls.index }, { label: stay.name, href: stay.url }, { label: 'Feuille de bar' }]}
        title="Feuille de bar"
        phrase={`${stay.name}, ${stay.dates}.`}
        intro={`Prix public du catalogue au ${pricedOn}. Les consommations s’ajoutent au total du séjour${imposed ? ', en plus du prix imposé' : ''}.`}
      />
      <div className="ui-set-split is-flip">
        <div className="ui-sy-stick">
          <Photos photos={photos} url={urls.photos} />
        </div>
        {items.length === 0 ? (
          <Card title="Les consommations">
            <Empty title="Aucun article au bar">{urls.catalog ? <a href={urls.catalog}>Ouvrir le catalogue</a> : 'Il faut d’abord en ajouter au catalogue.'}</Empty>
          </Card>
        ) : (
          // Après l'enregistrement, la feuille repart de ce que Rails a gardé.
          <Quantities key={items.map((item) => `${item.id}:${item.quantity}`).join()} items={items} url={urls.submit} />
        )}
      </div>
    </>
  )
}

function Photos({ photos, url }: { photos: Props['photos']; url: string }) {
  const [round, setRound] = useState(0)
  const [sending, setSending] = useState(false)
  const send = (files: File[]) => {
    if (files.length === 0) return
    router.post(url, { photos: files }, { ...keepScroll, forceFormData: true, onStart: () => setSending(true), onFinish: () => (setSending(false), setRound((value) => value + 1)) })
  }
  return (
    <Card title="Photo de la feuille" badge={photos.length > 1 ? photos.length : undefined}>
      <div className="ui-sy-photos">
        {photos.length === 0 && <p className="ui-muted">Ajoute celle que le groupe a rendue : elle reste jointe au séjour.</p>}
        {photos.map((photo) => (
          <figure key={photo.id}>
            <a href={photo.url} target="_blank" rel="noreferrer" title="Ouvrir en grand">
              <img src={photo.url} alt={`Feuille de bar, ${photo.name}`} />
            </a>
            <figcaption>
              Ajoutée le {photo.addedOn}
              <ActionButton small variant="ghost" href={photo.removeUrl} method="delete" confirm={{ title: 'Retirer cette photo du séjour ?', confirmLabel: 'Retirer la photo', danger: true }}>
                Retirer
              </ActionButton>
            </figcaption>
          </figure>
        ))}
        <FileField key={round} label={photos.length > 0 ? 'Ajouter une autre photo' : 'Ajouter une photo'} accept="image/*" multiple disabled={sending} hint={sending ? 'Envoi en cours…' : undefined} onFiles={send} />
      </div>
    </Card>
  )
}

function Quantities({ items, url }: { items: Item[]; url: string }) {
  const [search, setSearch] = useState('')
  const form = useForm({ quantities: Object.fromEntries(items.filter((item) => item.unitCents !== null).map((item) => [item.id, item.quantity])) as Record<string, string> })
  const { quantities } = form.data
  const amount = (item: Item) => count(quantities[item.id] ?? '') * (item.unitCents ?? 0)
  const total = items.reduce((sum, item) => sum + amount(item), 0)
  const shown = useMemo(() => items.filter((item) => fold(item.name).includes(fold(search.trim()))), [items, search])
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.patch(url, keepScroll)
  }

  return (
    <Card title="Les consommations" sub="Une case vide n’écrit rien ; vider une case déjà remplie retire la ligne.">
      <form className="ui-sy-sheet" onSubmit={submit} noValidate>
        <UnsavedGuard dirty={form.isDirty && !form.processing} />
        <div className="ui-sy-total">
          <label className="ui-search">
            <Icon name="search" size={16} />
            <span className="ui-sr">Chercher un article</span>
            <input type="search" className="ui-input" placeholder="Chercher un article…" value={search} onChange={({ target }) => setSearch(target.value)} onKeyDown={(event) => event.key === 'Enter' && event.preventDefault()} />
          </label>
          <p aria-live="polite">
            Total <b>{formatCents(total)}</b>
          </p>
        </div>
        <Table
          caption="Les articles du bar"
          rows={shown}
          rowKey={(item) => item.id}
          group={(item) => item.category}
          empty={<Empty>Aucun article à ce nom.</Empty>}
          columns={[
            {
              key: 'name',
              label: 'Article',
              render: (item) => (
                <>
                  {item.name}
                  {item.memberPrice && <small className="ui-xp-sub">Sans prix public : prix sourcier</small>}
                </>
              ),
            },
            { key: 'price', label: 'Prix', align: 'right', render: (item) => (item.unitCents === null ? 'Pas de prix' : <Money cents={item.unitCents} />) },
            {
              key: 'quantity',
              label: 'Quantité',
              align: 'right',
              mobile: 'bare',
              render: (item) => (
                <span className="ui-sy-qty">
                  <input
                    className="ui-input"
                    type="number"
                    min={0}
                    step={1}
                    inputMode="numeric"
                    aria-label={`Quantité de ${item.name}`}
                    disabled={item.unitCents === null}
                    value={quantities[item.id] ?? ''}
                    onChange={({ target }) => form.setData('quantities', { ...quantities, [item.id]: target.value })}
                  />
                </span>
              ),
            },
            { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (item) => (amount(item) > 0 ? <Money cents={amount(item)} strong /> : null) },
          ]}
        />
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer la feuille
          </Button>
        </FormActions>
      </form>
    </Card>
  )
}
