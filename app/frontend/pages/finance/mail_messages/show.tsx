// UN MAIL de compta@, ses pièces et ce que Claudy propose d'en faire. Rendu par
// `Finance::MailMessagesController#show`.
import { Head } from '@inertiajs/react'

import { MailAttachment, type Attachment } from '../../../components/finance/MailAttachment'
import { ActionButton, Badge, Card, Disclosure, Empty, Notice, PageHeader } from '../../../components/ui'

export type Props = {
  mail: {
    subject: string
    sender: string
    address: string
    received: string
    mailbox: string
    nature: string | null
    problem: string | null
    pending: boolean
    handled: string | null
  }
  body: { main: string | null; quoted: string | null; pre: boolean }
  attachments: Attachment[]
  filters: { status?: string; q?: string }
  urls: { inbox: string; newInvoice: string; ignore: string; restore: string }
}

export default function Show({ mail, body, attachments, filters, urls }: Props) {
  return (
    <>
      <Head title={mail.subject} />
      <PageHeader
        dense
        crumbs={[{ label: 'Boite de réception', href: urls.inbox }, { label: mail.subject }]}
        title={mail.subject}
        actions={
          mail.pending ? (
            <ActionButton href={urls.ignore} data={filters}>
              Ignorer
            </ActionButton>
          ) : (
            <ActionButton href={urls.restore} data={filters}>
              Remettre dans la file
            </ActionButton>
          )
        }
      />
      <div className="ui-stack">
        {mail.handled && <Notice>{mail.handled}</Notice>}
        <div className="ui-bk-mail">
          <Card title={mail.sender} sub={`${mail.address} · ${mail.received} · ${mail.mailbox}`}>
            {mail.nature && (
              <p className="ui-hint">
                Jev y voit : <Badge>{mail.nature}</Badge>
              </p>
            )}
            {mail.problem && <Notice tone="todo">Pas de proposition : {mail.problem}</Notice>}
            {body.main ? <Body html={body.main} pre={body.pre} /> : !body.quoted && <Empty>Ce mail n’a pas de texte.</Empty>}
            {body.quoted && (
              <Disclosure summary="Le message cité">
                <Body html={body.quoted} pre={body.pre} />
              </Disclosure>
            )}
          </Card>
          <div className="ui-stack">
            {attachments.length === 0 && (
              <Empty title="Aucune pièce jointe">
                Si la facture est derrière un lien, télécharge-la puis dépose-la dans <a href={urls.newInvoice}>une nouvelle facture</a>.
              </Empty>
            )}
            {attachments.map((attachment) => (
              <MailAttachment key={attachment.id} attachment={attachment} />
            ))}
          </div>
        </div>
      </div>
    </>
  )
}

// Le HTML arrive assaini par Rails (`MailIntake::Body`) : du texte, sans style
// ni image de l'expéditeur.
function Body({ html, pre }: { html: string; pre: boolean }) {
  return <div className={`mail-body${pre ? ' ui-bk-pre' : ''}`} dangerouslySetInnerHTML={{ __html: html }} />
}
