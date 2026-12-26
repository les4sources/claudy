import { useId } from 'react'

import type { SelectOption } from './SearchableSelect'

// UN choix parmi quelques-uns (moins de sept), tous visibles d'un coup : des
// pastilles au lieu d'une liste à ouvrir. De vrais boutons radio dessous : les
// flèches du clavier passent de l'un à l'autre. Au-delà, `SearchableSelect`.
// Pour changer de vue ou filtrer une liste (une adresse), c'est `Segmented`.
export function ChoiceField({
  label,
  options,
  value,
  onChange,
  hint,
  error,
}: {
  label: string
  options: SelectOption[]
  value: string
  onChange: (value: string) => void
  hint?: string
  error?: string
}) {
  const id = useId()
  return (
    <fieldset className="ui-field ui-choice" aria-describedby={hint || error ? `${id}-help` : undefined}>
      <legend className="ui-label">{label}</legend>
      <div className="ui-chips">
        {options.map((option, index) => {
          const chosen = String(option.value) === value
          return (
            <label key={option.value} className="ui-chip" data-chosen={chosen || undefined}>
              <input
                className="ui-sr"
                type="radio"
                name={id}
                // L'erreur mène au premier choix (`FormErrors`).
                id={index === 0 ? id : undefined}
                aria-invalid={(index === 0 && error !== undefined) || undefined}
                aria-describedby={error ? `${id}-help` : undefined}
                checked={chosen}
                onChange={() => onChange(String(option.value))}
              />
              {option.label}
            </label>
          )
        })}
      </div>
      {(hint || error) && (
        <p id={`${id}-help`} className={error ? 'ui-error' : 'ui-hint'}>
          {error ?? hint}
        </p>
      )}
    </fieldset>
  )
}
