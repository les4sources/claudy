// Paramètres › Notifications : qui est « la comptabilité ». Rendu par
// `NotificationSettingsController#show`.
import { Head } from '@inertiajs/react'

import { useRecordForm } from '../../components/settings/useRecordForm'
import { Button, FormActions, FormSection, PageHeader, TextArea, UnsavedGuard } from '../../components/ui'

export type Props = { emails: string; urls: { submit: string; mine: string } }

export default function Show({ emails, urls }: Props) {
  const { bind, onSubmit, dirty, processing } = useRecordForm({
    initial: { emails },
    payload: (data) => ({ notification_settings: { accounting_notification_emails: data.emails } }),
    method: 'patch',
    url: urls.submit,
  })
  return (
    <>
      <Head title="Notifications" />
      <PageHeader title="Notifications" phrase="Qui Claudy prévient quand la comptabilité a besoin de quelqu’un." />
      <UnsavedGuard dirty={dirty} />
      <form className="ui-form" onSubmit={onSubmit} noValidate>
        <FormSection title="Destinataires comptables" hint="Une facture à valider, une information demandée sur une note de frais.">
          <TextArea
            label="Adresses email"
            rows={4}
            placeholder="compta@les4sources.be, tresorerie@les4sources.be"
            hint="Une par ligne, ou séparées par des virgules. Celles d’un compte Claudy reçoivent aussi la notification dans l’application."
            {...bind('emails')}
          />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={processing}>
            Enregistrer
          </Button>
        </FormActions>
      </form>
      <p className="ui-body ui-set-after">
        Recevoir aussi tes propres notifications par email est un choix personnel : il se règle dans <a href={urls.mine}>tes notifications</a>.
      </p>
    </>
  )
}
