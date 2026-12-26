import { useState } from 'react'

import { sendVisit } from '../../utils/visits'
import { ActionButton, Confirm, Menu, Money, type MenuItem } from '../ui'
import type { Statement } from './statements'

type Step = 'settle' | 'regenerate' | 'cancel'

// Les gestes d'un décompte : envoyer (puis relancer) devant, le reste sous
// « ⋯ ». Encaisser, régénérer et annuler demandent confirmation.
export function StatementActions({ statement }: { statement: Statement }) {
  const [step, setStep] = useState<Step | null>(null)
  const [busy, setBusy] = useState(false)
  const { urls } = statement

  const items: MenuItem[] = [{ label: 'Voir le décompte', icon: 'external', onSelect: () => window.open(urls.public, '_blank', 'noopener') }]
  if (!statement.settled) items.push({ label: 'Marquer réglé', icon: 'check', onSelect: () => setStep('settle') })
  if (statement.regenerable) {
    items.push({ label: 'Régénérer', icon: 'undo', onSelect: () => setStep('regenerate') })
    items.push({ label: 'Annuler le décompte', icon: 'trash', danger: true, onSelect: () => setStep('cancel') })
  }

  const confirm = async (url: string) => {
    setBusy(true)
    try {
      await sendVisit('post', url)
    } catch {
      // Refusé, ou connexion coupée : `Flash` dit pourquoi.
    } finally {
      setBusy(false)
      setStep(null)
    }
  }
  const shared = { busy, onCancel: () => setStep(null) }

  return (
    <div className="ui-ds-act">
      <ActionButton small icon="mail" href={statement.sent ? urls.remind : urls.send}>
        {statement.sent ? 'Relancer' : 'Envoyer'}
      </ActionButton>
      <Menu label={`Autres gestes, décompte de ${statement.account}`} items={items} />
      <Confirm {...shared} open={step === 'settle'} title={`${statement.account} a tout réglé ?`} confirmLabel="Marquer réglé" onConfirm={() => confirm(urls.settle)}>
        Un règlement daté d’aujourd’hui s’enregistre sur le compte, au plus pour <Money cents={statement.closingCents} strong />. Pour en préciser le moyen
        ou la date, passe par la fiche du compte.
      </Confirm>
      <Confirm {...shared} open={step === 'regenerate'} title="Régénérer ce décompte ?" confirmLabel="Régénérer" onConfirm={() => confirm(urls.regenerate)}>
        Il est remplacé par un décompte qui reprend tout ce que le grand livre porte aujourd’hui.
      </Confirm>
      <Confirm
        {...shared}
        danger
        open={step === 'cancel'}
        title="Annuler ce décompte ?"
        confirmLabel="Annuler le décompte"
        cancelLabel="Le garder"
        onConfirm={() => confirm(urls.cancel)}
      >
        Ses lignes sont déverrouillées et le compte revient dans « À émettre ».
      </Confirm>
    </div>
  )
}
