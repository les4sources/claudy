// Refuser une demande : le motif part tel quel au client.
// Rendu par `StaysController#refuse` (`Stays::DecisionProps`).
import { useForm } from '@inertiajs/react'

import { Decision, type DecisionStay, type DecisionUrls } from '../../components/stays/Decision'
import { Notice, TextArea } from '../../components/ui'

export type Props = { stay: DecisionStay; reachable: boolean; urls: DecisionUrls }

export default function Refuse({ stay, reachable, urls }: Props) {
  const form = useForm({ refusalReason: '' })
  const send = () => {
    if (!form.data.refusalReason.trim()) return form.setError('refusalReason', 'Écris un motif : le client le lira.')
    form.transform((data) => ({ refusal_reason: data.refusalReason }) as never)
    form.post(urls.submit)
  }

  return (
    <Decision
      title="Refuser la demande"
      phrase="Le séjour est annulé, ses dates sont libérées et une demande d’acompte encore en attente ne compte plus."
      stay={stay}
      urls={urls}
      submitLabel={reachable ? 'Refuser et prévenir le client' : 'Refuser la demande'}
      danger
      sending={form.processing}
      onSubmit={send}
    >
      {!reachable && (
        <Notice tone="todo" title="Aucun email ne partira">
          Ce client n’a pas d’adresse à lui. Le refus sera enregistré, mais c’est à toi de le prévenir.
        </Notice>
      )}
      <TextArea
        label={reachable ? 'Motif, envoyé au client' : 'Motif'}
        hint="Écris-le pour le client, il le lira tel quel. Par exemple : « Le gîte est déjà réservé à ces dates. »"
        rows={5}
        value={form.data.refusalReason}
        error={form.errors.refusalReason}
        onChange={({ target }) => {
          form.setData('refusalReason', target.value)
          form.clearErrors()
        }}
      />
    </Decision>
  )
}
