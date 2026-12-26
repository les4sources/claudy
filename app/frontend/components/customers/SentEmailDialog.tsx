// Un email envoyé au client, tel qu'il est parti. En lecture : le journal ne
// s'édite pas.
import { Dialog, Facts, type Fact } from '../ui'

export type SentEmail = {
  id: number
  subject: string
  to: string
  sentAt: string
  issue: string | null
  issueAt: string | null
  issueDetail: string | null
  tag: string | null
  html: string | null
  text: string | null
}

export function SentEmailDialog({ email, onClose }: { email: SentEmail | null; onClose: () => void }) {
  const facts: (Fact | false | null)[] = email
    ? [
        { label: 'Envoyé le', value: email.sentAt },
        { label: 'À', value: email.to },
        email.issue !== null && {
          label: 'Remise',
          value: (
            <>
              <b className="ui-warn-t">{email.issue}</b>
              {email.issueAt && ` (${email.issueAt})`}
              {email.issueDetail && <small className="ui-xp-sub">{email.issueDetail}</small>}
            </>
          ),
        },
        email.tag !== null && { label: 'Type', value: email.tag },
      ]
    : []
  return (
    <Dialog open={email !== null} onClose={onClose} title={email?.subject ?? ''} wide dirty={false}>
      <Facts items={facts.filter((fact): fact is Fact => Boolean(fact))} />
      {email?.html ? (
        // Le HTML d'un email porte ses propres styles : isolé, sans script ni navigation.
        <iframe className="ui-cu-mail" sandbox="" title="Contenu de l’email" srcDoc={email.html} />
      ) : email?.text ? (
        <div className="ui-cu-text">{email.text}</div>
      ) : (
        <p className="ui-empty">Le contenu de cet email n’a pas été conservé.</p>
      )}
    </Dialog>
  )
}
