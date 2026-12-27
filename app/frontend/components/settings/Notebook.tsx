// Un carnet sur un mois : le formulaire tant que c'est un brouillon, les chiffres
// figés une fois validé.
import { useState } from 'react'

import { centsToInput } from '../../utils/money'
import { Button, Card, Confirm, Facts, FormActions, FormErrors, Money, MoneyField, Notice, Status, TextArea, TextField, UnsavedGuard } from '../ui'
import { priceError } from './fields'
import { Gap } from './Gap'
import { useRecordForm } from './useRecordForm'

export type NotebookProps = {
  channel: string
  label: string
  keyword: string
  account: string | null
  state: 'todo' | 'draft' | 'validated'
  period: string
  sheetsTotalCents: number
  transferTotalCents: number
  cashTotalCents: number
  sheetNumbers: string
  notes: string
  receivedCents: number
  gapCents: number | null
  unmarkedCents: number
  transferGapCents: number
  validated: string | null
  url: string
}

const STATES = { todo: { kind: 'todo', label: 'À faire' }, draft: { kind: 'pre', label: 'Brouillon' }, validated: { kind: 'ok', label: 'Validé' } } as const

export function Notebook({ check, settingsUrl }: { check: NotebookProps; settingsUrl: string }) {
  return (
    <Card title={`Carnet ${check.label}`} sub={`Mot-clé ${check.keyword} → ${check.account ?? 'aucun compte de produit'}`}>
      <div className="ui-stack">
        <span>
          <Status {...STATES[check.state]} />
        </span>
        {!check.account && (
          <Notice tone="todo">
            Sans compte de produit, la banque ne peut rien dire de ce carnet. <a href={settingsUrl}>Régler les comptes</a>
          </Notice>
        )}
        {check.validated ? <Frozen check={check} /> : <Draft check={check} />}
      </div>
    </Card>
  )
}

function Frozen({ check }: { check: NotebookProps }) {
  return (
    <>
      <Facts
        items={[
          { label: 'Total des feuilles', value: <Money cents={check.sheetsTotalCents} /> },
          { label: 'Noté par QR ou virement', value: <Money cents={check.transferTotalCents} /> },
          { label: 'Noté en espèces', value: <Money cents={check.cashTotalCents} /> },
          { label: 'Reçu en banque (figé)', value: <Money cents={check.receivedCents} /> },
          { label: 'Écart', value: <Gap cents={check.gapCents ?? 0} /> },
        ]}
      />
      {check.unmarkedCents !== 0 && (
        <p>
          Dont <Money cents={check.unmarkedCents} /> noté sans case « payé par » cochée.
        </p>
      )}
      {check.transferGapCents !== 0 && (
        <p>
          QR et virements notés face à la banque : <Gap cents={check.transferGapCents} />.
        </p>
      )}
      <p className="ui-hint">
        {check.validated}
        {check.sheetNumbers && ` · feuilles n° ${check.sheetNumbers}`}
      </p>
      {check.notes && <p>{check.notes}</p>}
    </>
  )
}

const LABELS = { sheetsTotal: 'Total des feuilles', transferTotal: 'Dont QR ou virement', cashTotal: 'Dont espèces', sheetNumbers: 'N° des feuilles', notes: 'Notes' }
// Zéro sur un brouillon neuf : un champ vide, pas « 0 ».
const amountOf = (cents: number) => (cents === 0 ? '' : centsToInput(cents))

function Draft({ check }: { check: NotebookProps }) {
  const [freezing, setFreezing] = useState(false)
  const { errors, bind, send, onSubmit, dirty, processing } = useRecordForm({
    initial: {
      sheetsTotal: amountOf(check.sheetsTotalCents),
      transferTotal: amountOf(check.transferTotalCents),
      cashTotal: amountOf(check.cashTotalCents),
      sheetNumbers: check.sheetNumbers,
      notes: check.notes,
    },
    check: (data) => ({ sheetsTotal: priceError(data.sheetsTotal), transferTotal: priceError(data.transferTotal), cashTotal: priceError(data.cashTotal) }),
    payload: (data) => ({
      shop_monthly_check: { sheets_total: data.sheetsTotal, transfer_total: data.transferTotal, cash_total: data.cashTotal, sheet_numbers: data.sheetNumbers, notes: data.notes },
    }),
    method: 'patch',
    url: check.url,
  })
  return (
    <form className="ui-stack" onSubmit={onSubmit} noValidate aria-label={`Carnet ${check.label}`}>
      <UnsavedGuard dirty={dirty} />
      <FormErrors errors={errors} labels={LABELS} />
      <MoneyField label={LABELS.sheetsTotal} {...bind('sheetsTotal')} />
      <div className="ui-form-row">
        <MoneyField label={LABELS.transferTotal} {...bind('transferTotal')} />
        <MoneyField label={LABELS.cashTotal} {...bind('cashTotal')} />
      </div>
      <TextField label={LABELS.sheetNumbers} placeholder="12, 13, 14" {...bind('sheetNumbers')} />
      <TextArea label={LABELS.notes} rows={2} {...bind('notes')} />
      <Facts
        items={[
          { label: 'Reçu en banque', value: <Money cents={check.receivedCents} /> },
          ...(check.gapCents === null ? [] : [{ label: 'Écart provisoire', value: <Gap cents={check.gapCents} /> }]),
        ]}
      />
      <p className="ui-hint">Ces chiffres bougent tant que le contrôle n’est pas validé.</p>
      <FormActions>
        <Button type="submit" loading={processing}>
          Enregistrer
        </Button>
        <Button variant="primary" onClick={() => setFreezing(true)}>
          Valider et figer l’écart
        </Button>
      </FormActions>
      <Confirm
        open={freezing}
        title={`Valider le carnet ${check.label} de ${check.period} ?`}
        confirmLabel="Valider"
        onCancel={() => setFreezing(false)}
        onConfirm={() => {
          setFreezing(false)
          send({ validate: '1' })
        }}
      >
        L’écart ne bougera plus.
      </Confirm>
    </form>
  )
}
