// La ligne de garde : qui décroche maintenant, qui tient le téléphone les
// prochains jours, l'heure de bascule et les derniers appels. Le planning se
// modifie dans l'agenda. Données : `OnCall::PageProps`.
import { Head, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { ActionButton, Avatar, Button, Card, Empty, Facts, PageHeader, Row, Rows, Status, Table, TextField, type AvatarPerson, type StatusKind } from '../../components/ui'

type Reachable = { person: AvatarPerson; phone: string | null }
type Watcher = { id: number; person: AvatarPerson; ringing: boolean; reachable: boolean; url: string }

export type Props = {
  handoverHour: number
  now: { from: string; to: string; onCall: Reachable | null; backup: Reachable | null; fallback: string | null }
  settings: { number: string | null; token: boolean; account: boolean }
  days: { date: string; label: string; backup: string | null; watchers: Watcher[] }[]
  calls: { id: number; at: string; from: string; onCall: string | null; outcome: string | null; outcomeLabel: string; attempts: string[] }[]
  urls: { update: string; agenda: string }
}

const OUTCOMES: Record<string, StatusKind> = { answered_on_call: 'ok', answered_backup: 'ok', answered_fallback: 'ok', unanswered: 'no', error: 'no' }

export default function Show({ handoverHour, now, settings, days, calls, urls }: Props) {
  return (
    <>
      <Head title="Ligne de garde" />
      <PageHeader
        title="Ligne de garde"
        phrase={now.onCall ? `${now.onCall.person.name} décroche en ce moment.` : 'Personne de garde avec un numéro en ce moment.'}
        intro={`Un appel sur le numéro des 4 Sources sonne chez le veilleur de garde, puis chez le suppléant, puis au numéro de secours. La garde du jour court jusqu’au lendemain ${handoverHour}h.`}
        actions={
          <Button icon="calendar" href={urls.agenda}>
            Modifier le planning
          </Button>
        }
      />
      <div className="ui-stack">
        <div className="rp-pair">
          <Card title="En ce moment" sub={`Garde du ${now.from}, jusqu’au ${now.to} à ${handoverHour}h.`}>
            <Rows>
              <Step who={now.onCall} role="Veilleur, sonne en premier" missing="Personne de garde avec un numéro" />
              <Step who={now.backup} role="Suppléant, si le veilleur ne décroche pas" missing="Aucun suppléant" />
              <Row icon="phone" title={now.fallback ?? 'Aucun numéro de secours'} sub={[now.fallback ? 'Secours, en dernier recours' : 'L’appelant entend un message vocal']} />
            </Rows>
          </Card>
          <Card title="Réglages">
            <Handover hour={handoverHour} url={urls.update} />
            <div className="mt-5">
              <Facts
                items={[
                  { label: 'Numéro de la ligne', value: settings.number ?? <Missing name="TWILIO_PHONE_NUMBER" text="aucun appel n’est transféré" /> },
                  { label: 'Jeton Twilio', value: settings.token ? 'Configuré' : <Missing name="TWILIO_AUTH_TOKEN" text="les appels sont refusés" /> },
                  { label: 'Compte Twilio', value: settings.account ? 'Configuré' : <Missing name="TWILIO_ACCOUNT_SID" /> },
                ]}
              />
            </div>
          </Card>
        </div>

        <Card title="Qui tient le téléphone" sub="Quand plusieurs veilleurs sont de garde, désigne celui dont le téléphone sonne.">
          <Table
            caption="Les veilleurs des deux prochaines semaines"
            rows={days}
            rowKey={(day) => day.date}
            columns={[
              { key: 'day', label: 'Jour', render: (day) => day.label },
              { key: 'watchers', label: 'Veilleurs', render: (day) => <Watchers watchers={day.watchers} />, mobile: 'bare' },
              { key: 'backup', label: 'Suppléant', render: (day) => day.backup ?? <span className="ui-muted">Aucun</span> },
            ]}
          />
        </Card>

        <Card title="Derniers appels" badge={calls.length || undefined}>
          <Table
            caption="Les derniers appels reçus"
            rows={calls}
            rowKey={(call) => call.id}
            empty={<Empty>Aucun appel reçu pour l’instant.</Empty>}
            columns={[
              { key: 'at', label: 'Reçu le', render: (call) => call.at },
              { key: 'from', label: 'Appelant', render: (call) => <span className="whitespace-nowrap">{call.from}</span>, mobile: 'bare' },
              { key: 'onCall', label: 'De garde', render: (call) => call.onCall ?? '—' },
              { key: 'outcome', label: 'Issue', render: (call) => <Status kind={OUTCOMES[call.outcome ?? ''] ?? 'wait'} label={call.outcomeLabel} />, mobile: 'bare' },
              {
                key: 'attempts',
                label: 'Tentatives',
                render: (call) => (
                  <span className="ui-small ui-muted">
                    {call.attempts.map((attempt, index) => (
                      <span className="block" key={index}>
                        {attempt}
                      </span>
                    ))}
                  </span>
                ),
              },
            ]}
          />
        </Card>
      </div>
    </>
  )
}

function Step({ who, role, missing }: { who: Reachable | null; role: string; missing: string }) {
  if (!who) return <Row icon="phone" title={missing} sub={[role]} />
  return <Row lead={<Avatar person={who.person} />} title={who.person.name} sub={[who.phone, role]} />
}

function Missing({ name, text }: { name: string; text?: string }) {
  return (
    <>
      <Status kind="no" label="Manquant" />
      <small className="block ui-small ui-muted">
        {name}
        {text && ` : ${text}`}
      </small>
    </>
  )
}

function Handover({ hour, url }: { hour: number; url: string }) {
  const form = useForm({ handover_hour: String(hour) })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.patch(url, { preserveScroll: true })
  }
  return (
    <form className="rp-handover" onSubmit={submit}>
      <TextField
        label="Heure de bascule"
        hint="Heure de Bruxelles. Avant cette heure, c’est encore la garde de la veille."
        type="number"
        min={0}
        max={23}
        required
        value={form.data.handover_hour}
        onChange={(event) => form.setData('handover_hour', event.target.value)}
      />
      <Button type="submit" disabled={form.processing || !form.isDirty}>
        Enregistrer
      </Button>
    </form>
  )
}

function Watchers({ watchers }: { watchers: Watcher[] }) {
  if (watchers.length === 0) return <span className="ui-muted">Aucun veilleur</span>
  return (
    <ul className="rp-watch">
      {watchers.map((watcher) => (
        <li key={watcher.id}>
          <Avatar person={watcher.person} small />
          <span>{watcher.person.name}</span>
          {watcher.ringing ? (
            <Status kind="ok" label="Son téléphone sonne" />
          ) : watcher.reachable ? (
            <ActionButton small icon="phone" method="patch" href={watcher.url}>
              Faire sonner
            </ActionButton>
          ) : (
            <Status kind="off" label="Pas de numéro" />
          )}
        </li>
      ))}
    </ul>
  )
}
