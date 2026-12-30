import { useId, type InputHTMLAttributes, type ReactNode } from 'react'

import { Dot } from './Dot'
import type { SelectOption } from './SearchableSelect'

// `color` : une pastille de couleur devant le libellé (le type d'un rassemblement).
// `postit` : tout le choix prend la couleur du post-it (`.ui-postit-*`), son
// bouton radio visible (le type d'une note).
// `icon` : un petit dessin devant le libellé (le logo d'une plateforme).
export type ChoiceOption = SelectOption & { color?: string; postit?: string; icon?: ReactNode }

type Common = { label: string; options: ChoiceOption[]; hint?: string; error?: string }

// UN choix parmi quelques-uns (moins de sept), tous visibles d'un coup : des
// pastilles au lieu d'une liste à ouvrir. De vrais boutons radio dessous : les
// flèches du clavier passent de l'un à l'autre. Au-delà, `SearchableSelect`,
// sauf quand la couleur est ce qu'on choisit.
// Pour changer de vue ou filtrer une liste (une adresse), c'est `Segmented`.
export function ChoiceField({ value, onChange, ...field }: Common & { value: string; onChange: (value: string) => void }) {
  return (
    <Choices
      {...field}
      input={(option) => ({ type: 'radio', checked: String(option.value) === value, onChange: () => onChange(String(option.value)) })}
    />
  )
}

// PLUSIEURS choix parmi quelques-uns (les pôles concernés), ou aucun : les mêmes
// pastilles, de vraies cases à cocher dessous.
export function MultiChoiceField({ values, onChange, ...field }: Common & { values: string[]; onChange: (values: string[]) => void }) {
  return (
    <Choices
      {...field}
      input={(option) => {
        const choice = String(option.value)
        const checked = values.includes(choice)
        return { type: 'checkbox', checked, onChange: () => onChange(checked ? values.filter((other) => other !== choice) : [...values, choice]) }
      }}
    />
  )
}

function Choices({ label, options, hint, error, input }: Common & { input: (option: ChoiceOption) => InputHTMLAttributes<HTMLInputElement> }) {
  const id = useId()
  const help: ReactNode = error ?? hint
  return (
    <fieldset className="ui-field ui-choice" aria-describedby={help ? `${id}-help` : undefined}>
      <legend className="ui-label">{label}</legend>
      <div className="ui-chips">
        {options.map((option, index) => {
          const attributes = input(option)
          return (
            <label key={option.value} className={option.postit ? `ui-chip ui-chip-postit ui-postit-${option.postit}` : 'ui-chip'} data-chosen={attributes.checked || undefined}>
              <input
                className="ui-sr"
                name={id}
                // L'erreur mène au premier choix (`FormErrors`).
                id={index === 0 ? id : undefined}
                aria-invalid={(index === 0 && error !== undefined) || undefined}
                aria-describedby={error ? `${id}-help` : undefined}
                {...attributes}
              />
              {option.postit && <i className="ui-chip-radio" aria-hidden="true" />}
              {option.color && <Dot color={option.color} />}
              {option.icon}
              {option.label}
            </label>
          )
        })}
      </div>
      {help && (
        <p id={`${id}-help`} className={error ? 'ui-error' : 'ui-hint'}>
          {help}
        </p>
      )}
    </fieldset>
  )
}
