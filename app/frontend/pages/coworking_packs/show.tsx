// Un pack de coworking : ce qu'il en reste, ses journées réservées, son
// paiement par bon cadeau. Rendu par `CoworkingPacksController#show`
// (`Coworking::PackProps`).
import { Head, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { ActionButton, Badge, Button, Card, DateField, Empty, Facts, FormActions, Money, MoneyField, PageHeader, Row, Rows, Status, TextField } from '../../components/ui'
import { formatCents, isUnreadable, UNREADABLE_AMOUNT } from '../../utils/money'
import { keep } from '../../utils/visits'
import type { Pack } from './index'

export type Props = {
  pack: Pack & { canBook: boolean }
  reservations: { id: number; date: string; taken: number; url: string }[]
  dailyCapacity: number
  voucher: {
    redemptions: { id: number; code: string; amount: string; voucherUrl: string; cancelUrl: string }[]
    payableCents: number
    url: string
  }
  urls: { index: string; customer: string; destroy: string; reserve: string }
}

export default function Show({ pack, reservations, dailyCapacity, voucher, urls }: Props) {
  return (
    <>
      <Head title={`Coworking, ${pack.client}`} />
      <PageHeader
        crumbs={[{ label: 'Coworking', href: urls.index }, { label: pack.client }]}
        title={pack.client}
        tags={<Status {...pack.payment} />}
        phrase={pack.daysRemaining === 0 ? 'Toutes les journées sont prises.' : `Il reste ${pack.daysRemaining} journée${pack.daysRemaining > 1 ? 's' : ''} sur ${pack.daysTotal}.`}
        actions={
          <ActionButton
            variant="ghost"
            icon="trash"
            href={urls.destroy}
            method="delete"
            confirm={{ title: 'Supprimer ce pack ?', text: 'Ses journées réservées partent avec lui.', confirmLabel: 'Supprimer le pack', danger: true }}
          >
            Supprimer
          </ActionButton>
        }
      />
      <div className="ui-xp-cols">
        <Card title="Journées réservées" badge={reservations.length || undefined}>
          {pack.canBook ? (
            <ReserveForm url={urls.reserve} capacity={dailyCapacity} />
          ) : (
            <p className="ui-hint">{pack.expired ? 'Ce pack est expiré : on ne peut plus y réserver.' : 'Plus aucune journée disponible sur ce pack.'}</p>
          )}
          {reservations.length === 0 && <Empty>Aucune journée réservée pour l’instant.</Empty>}
          <Rows>
            {reservations.map((reservation) => (
              <Row
                key={reservation.id}
                title={reservation.date}
                sub={[`${reservation.taken} bureau${reservation.taken > 1 ? 'x' : ''} pris sur ${dailyCapacity} ce jour-là`]}
                aside={
                  <ActionButton
                    small
                    href={reservation.url}
                    method="delete"
                    confirm={{ title: 'Annuler cette journée ?', text: `${reservation.date} redevient libre et la journée revient sur le pack.`, confirmLabel: 'Annuler la journée', cancelLabel: 'Garder la journée', danger: true }}
                  >
                    Annuler
                  </ActionButton>
                }
              />
            ))}
          </Rows>
        </Card>
        <div className="ui-stack">
          <Card title="Le pack">
            <Facts
              items={[
                { label: 'Client', value: <a href={urls.customer}>{pack.client}</a> },
                { label: 'Pack', value: pack.name },
                { label: 'Prix', value: <Money cents={pack.priceCents} /> },
                {
                  label: 'Expire le',
                  value: (
                    <>
                      {pack.expiresOn} {pack.expired && <Badge tone="red">expiré</Badge>}
                    </>
                  ),
                },
              ]}
            />
          </Card>
          {(voucher.redemptions.length > 0 || voucher.payableCents > 0) && <Voucher voucher={voucher} />}
        </div>
      </div>
    </>
  )
}

function ReserveForm({ url, capacity }: { url: string; capacity: number }) {
  const form = useForm({ date: '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.date) return form.setError('date', 'Choisis une date.')
    form.transform((data) => ({ coworking_reservation: { date: data.date } }))
    form.post(url, { ...keep, onSuccess: (page) => page.flash?.alert || form.reset() })
  }
  return (
    <form className="ui-cw-day" onSubmit={submit} noValidate>
      <DateField
        label="Réserver une journée"
        hint={`Du lundi au vendredi, ${capacity} bureaux par jour.`}
        value={form.data.date}
        error={form.errors.date}
        onChange={(event) => {
          form.setData('date', event.target.value)
          form.clearErrors()
        }}
      />
      <Button type="submit" loading={form.processing}>
        Réserver
      </Button>
    </form>
  )
}

// Payer avec un bon cadeau (Michael, 2026-11-29).
function Voucher({ voucher }: { voucher: Props['voucher'] }) {
  const form = useForm({ code: '', amount: '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    if (!form.data.code.trim()) return form.setError('code', 'Recopie le code du bon.')
    if (isUnreadable(form.data.amount)) return form.setError('amount', UNREADABLE_AMOUNT)
    form.transform((data) => ({ redemption: data }))
    form.post(voucher.url, { ...keep, onSuccess: (page) => page.flash?.alert || form.reset() })
  }
  return (
    <Card title="Bon cadeau">
      <Rows>
        {voucher.redemptions.map((redemption) => (
          <Row
            key={redemption.id}
            title={`Bon ${redemption.code}`}
            href={redemption.voucherUrl}
            sub={[`${redemption.amount} utilisés`]}
            aside={
              <ActionButton
                small
                href={redemption.cancelUrl}
                method="delete"
                confirm={{ title: `Annuler l’utilisation du bon ${redemption.code} ?`, text: `${redemption.amount} reviennent sur le bon.`, confirmLabel: 'Annuler l’utilisation', cancelLabel: 'Garder', danger: true }}
              >
                Annuler
              </ActionButton>
            }
          />
        ))}
      </Rows>
      {voucher.payableCents > 0 && (
        <form className="ui-form" onSubmit={submit} noValidate>
          <TextField
            label="Code du bon"
            placeholder="4S-XXXX-XXXX"
            autoComplete="off"
            autoCapitalize="characters"
            spellCheck={false}
            value={form.data.code}
            error={form.errors.code}
            onChange={(event) => form.setData('code', event.target.value)}
          />
          <MoneyField
            label="Montant (facultatif)"
            hint={`Vide : tout ce que le bon peut payer, au plus ${formatCents(voucher.payableCents)}.`}
            value={form.data.amount}
            error={form.errors.amount}
            onChange={(event) => form.setData('amount', event.target.value)}
          />
          <FormActions>
            <Button type="submit" loading={form.processing}>
              Utiliser le bon
            </Button>
          </FormActions>
        </form>
      )}
    </Card>
  )
}
