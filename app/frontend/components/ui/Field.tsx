import { useId, type InputHTMLAttributes, type ReactNode, type TextareaHTMLAttributes } from 'react'

// Champs de formulaire des écrans React : un libellé, le champ, une aide ou
// l'erreur renvoyée par Rails (`errors` d'Inertia), toujours au même endroit.
// Mêmes classes partout (`.ui-field`, `.ui-label`, `.ui-input`, `.ui-hint`,
// `.ui-error`) : un formulaire se lit pareil d'un écran à l'autre.
//
// Les listes passent par `SearchableSelect`, jamais par un <select> nu.

type Common = { label: string; hint?: ReactNode; error?: string; hideLabel?: boolean }

export function Field({
  label,
  hint,
  error,
  hideLabel = false,
  htmlFor,
  children,
}: Common & { htmlFor: string; children: ReactNode }) {
  return (
    <div className="ui-field">
      <label className={hideLabel ? 'ui-sr' : 'ui-label'} htmlFor={htmlFor}>
        {label}
      </label>
      {children}
      {(hint || error) && (
        <p id={`${htmlFor}-help`} className={error ? 'ui-error' : 'ui-hint'}>
          {error ?? hint}
        </p>
      )}
    </div>
  )
}

function describe(id: string, hint?: ReactNode, error?: string) {
  return {
    'aria-invalid': error ? true : undefined,
    'aria-describedby': hint || error ? `${id}-help` : undefined,
  }
}

export function TextField({
  label,
  hint,
  error,
  hideLabel,
  id: givenId,
  className = '',
  ...input
}: Common & InputHTMLAttributes<HTMLInputElement>) {
  const autoId = useId()
  const id = givenId ?? autoId
  return (
    <Field label={label} hint={hint} error={error} hideLabel={hideLabel} htmlFor={id}>
      <input id={id} type="text" className={`ui-input ${className}`.trim()} {...describe(id, hint, error)} {...input} />
    </Field>
  )
}

export function TextArea({
  label,
  hint,
  error,
  hideLabel,
  id: givenId,
  rows = 4,
  ...area
}: Common & TextareaHTMLAttributes<HTMLTextAreaElement>) {
  const autoId = useId()
  const id = givenId ?? autoId
  return (
    <Field label={label} hint={hint} error={error} hideLabel={hideLabel} htmlFor={id}>
      <textarea id={id} rows={rows} className="ui-input ui-textarea" {...describe(id, hint, error)} {...area} />
    </Field>
  )
}

// Une date au format ISO (`2026-12-21`), comme Rails l'attend et la renvoie.
export function DateField(props: Common & Omit<InputHTMLAttributes<HTMLInputElement>, 'type'>) {
  return <TextField {...props} type="date" />
}

// Un montant en euros tapé comme on le dit (« 12,50 », « 12.5 », « 1 200 »).
// La valeur reste le texte tapé ; `euros()` / `toCents()` (utils/money) le
// lisent au moment d'envoyer.
export function MoneyField({
  label,
  hint,
  error,
  hideLabel,
  id: givenId,
  ...input
}: Common & Omit<InputHTMLAttributes<HTMLInputElement>, 'type'>) {
  const autoId = useId()
  const id = givenId ?? autoId
  return (
    <Field label={label} hint={hint} error={error} hideLabel={hideLabel} htmlFor={id}>
      <span className="ui-money">
        <input
          id={id}
          type="text"
          inputMode="decimal"
          autoComplete="off"
          className="ui-input"
          {...describe(id, hint, error)}
          {...input}
        />
        <span className="ui-money-u" aria-hidden="true">
          €
        </span>
      </span>
    </Field>
  )
}

export function CheckboxField({
  label,
  hint,
  error,
  id: givenId,
  ...input
}: Omit<Common, 'hideLabel'> & Omit<InputHTMLAttributes<HTMLInputElement>, 'type'>) {
  const autoId = useId()
  const id = givenId ?? autoId
  return (
    <div className="ui-field">
      <label className="ui-checkbox" htmlFor={id}>
        <input id={id} type="checkbox" {...describe(id, hint, error)} {...input} />
        <span>{label}</span>
      </label>
      {(hint || error) && (
        <p id={`${id}-help`} className={error ? 'ui-error' : 'ui-hint'}>
          {error ?? hint}
        </p>
      )}
    </div>
  )
}

// Un fichier (pièce, photo). Avec `useForm` d'Inertia, un `File` dans les
// données fait partir la requête en multipart tout seul : pas de piège
// `multipart: true` à oublier comme avec `file_field_tag`.
export function FileField({
  label,
  hint,
  error,
  hideLabel,
  id: givenId,
  onFiles,
  ...input
}: Common &
  Omit<InputHTMLAttributes<HTMLInputElement>, 'type' | 'onChange' | 'value'> & {
    onFiles: (files: File[]) => void
  }) {
  const autoId = useId()
  const id = givenId ?? autoId
  return (
    <Field label={label} hint={hint} error={error} hideLabel={hideLabel} htmlFor={id}>
      <input
        id={id}
        type="file"
        className="ui-file"
        {...describe(id, hint, error)}
        {...input}
        onChange={(event) => onFiles(Array.from(event.target.files ?? []))}
      />
    </Field>
  )
}

// Les boutons au pied d'un formulaire : l'action principale d'abord.
export function FormActions({ children }: { children: ReactNode }) {
  return <div className="ui-form-act">{children}</div>
}
