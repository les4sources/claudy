// Un hébergement et le calendrier de son annonce Airbnb (`Settings::LodgingProps`).
import { FormSection, TextField } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type LodgingFormProps = RecordShell & { name: string; lodging: { airbnbIcalUrl: string } }

const LABELS = { airbnb_ical_url: 'Lien du calendrier Airbnb (.ics)' }

export function LodgingForm({ name, lodging, ...shell }: LodgingFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Hébergements"
      title={name}
      initial={{ airbnb_ical_url: lodging.airbnbIcalUrl }}
      labels={LABELS}
      payload={(data) => ({ lodging: data })}
      submitLabel="Enregistrer"
    >
      {({ bind }) => (
        <FormSection title="Airbnb">
          <TextField
            label={LABELS.airbnb_ical_url}
            type="url"
            autoComplete="off"
            placeholder="https://www.airbnb.com/calendar/ical/…"
            hint="Sur Airbnb, sur un ordinateur : Calendrier, choisis l’annonce, Disponibilité, puis « Se connecter à un autre site web ». Copie le lien du calendrier Airbnb et colle-le ici. Laisse vide si l’hébergement n’est pas sur Airbnb."
            {...bind('airbnb_ical_url')}
          />
        </FormSection>
      )}
    </RecordForm>
  )
}
