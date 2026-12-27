// L'hébergement : un gîte entier choisi nuit par nuit, ou seulement des
// chambres. Une nuit déjà prise se choisit quand même : le formulaire demande
// alors de la forcer.
import { formatEuros } from '../../../utils/money'
import { dayLabel } from '../../../utils/month'
import { plural } from '../../../utils/plural'
import { Button, CheckboxField, ChoiceField, Icon, Notice, SearchableSelect } from '../../ui'
import { nightsOf, shortDate, takenNights, toggleAllNights, toggleNight } from './model'
import { Grid, NoDates, Section } from './Section'
import type { Live, Part } from './types'

export function LodgingSection({ values, set, errors, options, live }: Part & { live: Live }) {
  const nights = nightsOf(values)
  const names = Object.fromEntries(options.lodgings.map(({ value, label }) => [value, label]))
  const chosen = values.roomsMode ? [values.lodgingId] : values.lodgingNights.slice(0, nights.length)
  const parts = [...new Set(chosen.filter((id) => names[id]))].map((id) =>
    values.roomsMode ? `${names[id]}, ${plural(values.roomIds.length, 'chambre')}` : `${names[id]}, ${plural(chosen.filter((other) => other === id).length, 'nuit')}`,
  )
  if (values.extraLodging && options.extra) parts.push(options.extra.name)
  const taken = takenNights(values, live.freeNights)

  return (
    <Section icon="bed" title="Hébergement" summary={parts.join(' ; ')} failed={Boolean(errors.lodgingId)}>
      <ChoiceField
        label="Ce qu’on réserve"
        options={[
          { value: 'lodging', label: 'Gîte entier' },
          { value: 'rooms', label: 'Chambres seules' },
        ]}
        value={values.roomsMode ? 'rooms' : 'lodging'}
        onChange={(mode) => set({ roomsMode: mode === 'rooms' })}
      />
      {values.roomsMode ? (
        <Rooms values={values} set={set} errors={errors} options={options} free={live.roomsFree} />
      ) : nights.length === 0 ? (
        <NoDates what="l’hébergement nuit par nuit" />
      ) : (
        <>
          <Grid
            label="Gîte de chaque nuit"
            columns={nights.map((night, index) => ({ key: night, title: `Nuit ${index + 1}`, date: shortDate(night) }))}
            rows={options.lodgings.map((lodging) => ({
              key: lodging.value,
              head: (
                <>
                  {lodging.label}
                  {lodging.hint && <small>{lodging.hint}</small>}
                  {nights.length > 1 && (
                    <Button small variant="ghost" aria-label={`${lodging.label}, toutes les nuits`} onClick={() => set({ lodgingNights: toggleAllNights(values.lodgingNights, lodging.value, nights, live.freeNights[lodging.value]) })}>
                      Toutes les nuits
                    </Button>
                  )}
                </>
              ),
              cell: (index) => {
                const free = live.freeNights[lodging.value]
                const on = values.lodgingNights[index] === lodging.value
                const busy = free?.[index] === false
                return (
                  <button
                    type="button"
                    className={`ui-sf-cell${busy ? ' is-taken' : ''}`}
                    aria-pressed={on}
                    aria-label={`${lodging.label}, nuit du ${dayLabel(nights[index]).toLowerCase()}${busy ? ', déjà prise' : ''}`}
                    onClick={() => set({ lodgingNights: toggleNight(values.lodgingNights, index, lodging.value, nights, free) })}
                  >
                    {on ? <Icon name="check" size={18} /> : busy ? 'Pris' : ''}
                  </button>
                )
              },
            }))}
          />
          {taken.length > 0 && <Force values={values} set={set} text={`Déjà ${taken.length > 1 ? 'prises' : 'prise'} : ${taken.map((night) => shortDate(night)).join(', ')}.`} />}
        </>
      )}
      {options.extra && (
        <CheckboxField
          label={`En plus du gîte : ${options.extra.name}, pour tout le séjour (${formatEuros(options.extra.nightCents)} la nuit)`}
          checked={values.extraLodging}
          onChange={({ target }) => set({ extraLodging: target.checked })}
        />
      )}
    </Section>
  )
}

function Rooms({ values, set, errors, options, free }: Part & { free: boolean | null }) {
  const lodging = options.lodgings.find(({ value }) => value === values.lodgingId)
  return (
    <>
      <SearchableSelect
        label="Gîte"
        options={options.lodgings}
        value={values.lodgingId}
        placeholder="Choisir un gîte…"
        error={errors.lodgingId}
        onChange={(lodgingId) => set(lodgingId === values.lodgingId ? {} : { lodgingId, roomIds: [] })}
      />
      {lodging && lodging.rooms.length === 0 && <p className="ui-hint">Aucune chambre déclarée pour cet hébergement.</p>}
      {lodging && lodging.rooms.length > 0 && (
        <fieldset className="ui-sf-rooms">
          <legend className="ui-label">Chambres</legend>
          {lodging.rooms.map((room) => (
            <CheckboxField
              key={room.value}
              label={room.label}
              checked={values.roomIds.includes(room.value)}
              onChange={({ target }) => set({ roomIds: target.checked ? [...values.roomIds, room.value] : values.roomIds.filter((id) => id !== room.value) })}
            />
          ))}
        </fieldset>
      )}
      <p className="ui-hint">Pas de calcul automatique pour des chambres seules : écris le montant demandé à côté du devis.</p>
      {free === true && <Notice tone="ok">Ces chambres sont libres à ces dates.</Notice>}
      {free === false && <Force values={values} set={set} text="Ces chambres sont déjà prises à ces dates." />}
    </>
  )
}

function Force({ values, set, text }: Pick<Part, 'values' | 'set'> & { text: string }) {
  return (
    <Notice tone={values.forceAvailability ? 'todo' : 'no'} title={text}>
      <CheckboxField label="Réserver quand même" checked={values.forceAvailability} onChange={({ target }) => set({ forceAvailability: target.checked })} />
    </Notice>
  )
}
