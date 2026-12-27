// Un hébergement et le calendrier de son annonce Airbnb (`Settings::LodgingProps`).
import { FormSection, TextField } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type LodgingFormProps = RecordShell & { name: string; lodging: { airbnbIcalUrl: string } }

const LABELS = { airbnbIcalUrl: 'Lien du calendrier Airbnb (.ics)' }

export function LodgingForm({ name, lodging, ...shell }: LodgingFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Hébergements"
      title={name}
      initial={{ airbnbIcalUrl: lodging.airbnbIcalUrl }}
      labels={LABELS}
      payload={(data) => ({ lodging: { airbnb_ical_url: data.airbnbIcalUrl } })}
      submitLabel="Enregistrer"
    >
      {({ bind }) => (
        <FormSection title="Airbnb">
          <TextField
            label={LABELS.airbnbIcalUrl}
            type="url"
            autoComplete="off"
            placeholder="https://www.airbnb.com/calendar/ical/…"
            hint="Sur Airbnb, sur un ordinateur : Calendrier, choisis l’annonce, Disponibilité, puis « Se connecter à un autre site web ». Copie le lien du calendrier Airbnb et colle-le ici. Laisse vide si l’hébergement n’est pas sur Airbnb."
            {...bind('airbnbIcalUrl')}
          />
        </FormSection>
      )}
    </RecordForm>
  )
}
