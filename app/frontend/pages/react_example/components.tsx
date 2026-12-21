// Vitrine du socle commun des écrans React (lot 0, 2026-12-21) : chaque
// composant de `components/ui` en situation, et l'aller-retour complet d'un
// formulaire Inertia (erreurs de Rails sous les champs, message flash au
// succès). Rendu par `ReactExampleController#components`. Rien n'est enregistré.
import { Head, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import {
  Card,
  CheckboxField,
  Confirm,
  DateField,
  Dialog,
  FormActions,
  MoneyField,
  PageHeader,
  SearchableSelect,
  Segmented,
  Table,
  TextArea,
  TextField,
  type SelectOption,
} from '../../components/ui'
import { toCents } from '../../utils/money'

export type Props = {
  accounts: SelectOption[]
  submitUrl: string
  rows: { id: number; name: string; dates: string; paid: string }[]
}

export default function Components({ accounts, submitUrl, rows }: Props) {
  const form = useForm({ label: '', amount: '', accountId: '', date: '', note: '', paid: false })
  const [drawer, setDrawer] = useState(false)
  const [confirm, setConfirm] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((data) => ({
      essai: {
        label: data.label,
        amount_cents: toCents(data.amount) ?? 0,
        account_id: data.accountId,
        date: data.date,
        note: data.note,
        paid: data.paid,
      },
    }))
    form.post(submitUrl, { preserveScroll: true, onSuccess: () => form.reset() })
  }

  // Un champ corrigé perd son erreur tout de suite, sans attendre l'envoi.
  const errorKeys = { label: 'label', amount: 'amountCents', accountId: 'accountId' } as const
  const set = (key: keyof typeof errorKeys, value: string) => {
    form.setData(key, value)
    form.clearErrors(`essai.${errorKeys[key]}` as never)
  }

  // Les erreurs de Rails arrivent sous la clé du paramètre, passée en
  // camelCase comme toutes les props (`essai.amount_cents` → `essai.amountCents`).
  const error = (key: string) => (form.errors as Record<string, string>)[`essai.${key}`]

  return (
    <>
      <Head title="Socle React" />
      <PageHeader
        over="Nouvelle interface"
        title="Socle des écrans React"
        phrase={<>Les briques communes de chaque écran porté en React.</>}
        actions={
          <Segmented
            label="Vue"
            items={[
              { label: 'Socle', href: '/exemple-react/socle', current: true },
              { label: 'Exemple', href: '/exemple-react' },
            ]}
          />
        }
      />

      <div className="ui-stack">
        <Card title="Formulaire">
          <form className="ui-form" onSubmit={submit} noValidate>
            <div className="ui-form-row">
              <TextField
                label="Libellé"
                value={form.data.label}
                onChange={(event) => set('label', event.target.value)}
                error={error('label')}
                placeholder="Courses pour le buffet"
              />
              <MoneyField
                label="Montant"
                value={form.data.amount}
                onChange={(event) => set('amount', event.target.value)}
                error={error('amountCents')}
                hint="« 12,50 » ou « 1 200 »"
                placeholder="0,00"
              />
            </div>
            <div className="ui-form-row">
              <SearchableSelect
                label="Compte de charges"
                options={accounts}
                value={form.data.accountId}
                onChange={(value) => set('accountId', value)}
                error={error('accountId')}
                placeholder="Chercher un compte (« buffet », « 6011 »…)"
                clearable
              />
              <DateField label="Date" value={form.data.date} onChange={(event) => form.setData('date', event.target.value)} />
            </div>
            <TextArea
              label="Note"
              value={form.data.note}
              onChange={(event) => form.setData('note', event.target.value)}
              hint="Facultatif."
            />
            <CheckboxField
              label="Déjà payé"
              checked={form.data.paid}
              onChange={(event) => form.setData('paid', event.target.checked)}
            />
            <FormActions>
              <button className="ui-btn ui-btn-p" type="submit" disabled={form.processing}>
                Envoyer l’essai
              </button>
              <button className="ui-btn" type="button" onClick={() => form.reset()}>
                Vider
              </button>
            </FormActions>
          </form>
        </Card>

        <Card title="Tableau" badge={rows.length}>
          <Table
            caption="Prochains séjours"
            rows={rows}
            rowKey={(row) => row.id}
            empty={<p className="ui-muted">Aucun séjour à venir.</p>}
            columns={[
              { key: 'name', label: 'Séjour', render: (row) => <a href={`/stays/${row.id}`}>{row.name}</a> },
              { key: 'dates', label: 'Dates', render: (row) => row.dates },
              { key: 'paid', label: 'Encaissé', align: 'right', render: (row) => row.paid },
            ]}
          />
        </Card>

        <Card title="Fenêtres">
          <div className="ui-form-act">
            <button className="ui-btn" type="button" onClick={() => setDrawer(true)}>
              Ouvrir le panneau
            </button>
            <button className="ui-btn" type="button" onClick={() => setConfirm(true)}>
              Demander une confirmation
            </button>
          </div>
        </Card>
      </div>

      <Dialog
        kind="drawer"
        open={drawer}
        onClose={() => setDrawer(false)}
        over="Panneau"
        title="Une fiche en panneau"
        footer={
          <button className="ui-btn ui-btn-p" type="button" onClick={() => setDrawer(false)}>
            Fermer
          </button>
        }
      >
        <p>Le panneau glisse depuis la droite, comme la fiche séjour. Échap ou un clic sur le fond le ferment.</p>
      </Dialog>

      <Confirm
        open={confirm}
        title="Supprimer cet essai ?"
        confirmLabel="Supprimer"
        danger
        onConfirm={() => setConfirm(false)}
        onCancel={() => setConfirm(false)}
      >
        <p>Rien n’est vraiment supprimé : c’est la fenêtre qui remplace le « Tu es sûr·e ? » du navigateur.</p>
      </Confirm>
    </>
  )
}
