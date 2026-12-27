import { useState } from 'react'

import { formatCents } from '../../utils/money'
import { plural } from '../../utils/plural'
import { Button, Card, DateField, SearchableSelect, type SelectOption } from '../ui'

export type Sepa = { url: string; entityId: number; today: string; accounts: SelectOption[] }

// Le fichier de virements SEPA (pain.001) des dettes cochées. Un vrai
// formulaire HTML : la réponse est un FICHIER, qu'Inertia ne sait pas recevoir.
// Il ne paie rien dans Claudy, et le serveur relit chaque dette dans la file.
export function SepaForm({
  sepa,
  keys,
  cents,
  allChosen,
  onToggleAll,
}: {
  sepa: Sepa
  keys: string[]
  cents: number
  allChosen: boolean
  onToggleAll: () => void
}) {
  const [account, setAccount] = useState(String(sepa.accounts[0]?.value ?? ''))
  const [date, setDate] = useState(sepa.today)
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content

  return (
    <Card
      title="Fichier de virements SEPA"
      sub="Coche les virements à faire et génère le fichier. Dans Triodos Internet Banking : Opérations, puis Importation, puis autorise le lot."
    >
      <form method="post" action={sepa.url}>
        {token && <input type="hidden" name="authenticity_token" value={token} />}
        <input type="hidden" name="legal_entity_id" value={sepa.entityId} />
        {keys.map((key) => (
          <input key={key} type="hidden" name="payables[]" value={key} />
        ))}
        <div className="ui-bk-sepa">
          {sepa.accounts.length === 1 ? (
            <div className="ui-field">
              <span className="ui-label">Depuis le compte</span>
              <input type="hidden" name="cash_account_id" value={account} />
              <strong>{sepa.accounts[0]?.label}</strong>
            </div>
          ) : (
            <SearchableSelect label="Depuis le compte" name="cash_account_id" required options={sepa.accounts} value={account} onChange={setAccount} />
          )}
          <DateField label="Exécution le" name="execution_date" min={sepa.today} value={date} onChange={(event) => setDate(event.target.value)} />
        </div>
        <div className="ui-bk-inline ui-bk-sepa-f">
          <p className="ui-bk-grow" aria-live="polite">
            <strong>{keys.length === 0 ? 'Aucun virement coché' : `${plural(keys.length, 'virement coché', 'virements cochés')} · ${formatCents(cents)}`}</strong>
          </p>
          <Button variant="ghost" onClick={onToggleAll}>
            {allChosen ? 'Tout décocher' : 'Tout cocher'}
          </Button>
          <Button type="submit" variant="primary" icon="download" disabled={keys.length === 0}>
            Générer le fichier SEPA
          </Button>
        </div>
        <p className="ui-hint">Le fichier ne paie rien dans Claudy : chaque dette reste ici jusqu’à ce que le relevé ramène son virement et que tu le rapproches dans « À affecter ».</p>
      </form>
    </Card>
  )
}
