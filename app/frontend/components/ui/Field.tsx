import { useEffect, useId, useLayoutEffect, useRef, useState, type InputHTMLAttributes, type ReactNode, type TextareaHTMLAttributes } from 'react'

import { isUnreadable, UNREADABLE_AMOUNT } from '../../utils/money'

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
// En quittant le champ, un texte qui n'est pas un montant se dit dessous.
// La valeur reste le texte tapé ; `euros()` / `toCents()` (utils/money) le
// lisent au moment d'envoyer.
export function MoneyField({
  label,
  hint,
  error,
  hideLabel,
  id: givenId,
  onChange,
  onBlur,
  ...input
}: Common & Omit<InputHTMLAttributes<HTMLInputElement>, 'type'>) {
  const autoId = useId()
  const id = givenId ?? autoId
  const [unreadable, setUnreadable] = useState(false)
  const problem = error ?? (unreadable ? UNREADABLE_AMOUNT : undefined)
  return (
    <Field label={label} hint={hint} error={problem} hideLabel={hideLabel} htmlFor={id}>
      <span className="ui-money">
        <input
          id={id}
          type="text"
          inputMode="decimal"
          autoComplete="off"
          className="ui-input"
          {...describe(id, hint, problem)}
          {...input}
          onChange={(event) => {
            setUnreadable(false)
            onChange?.(event)
          }}
          onBlur={(event) => {
            setUnreadable(isUnreadable(event.target.value))
            onBlur?.(event)
          }}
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

// Une SECTION de formulaire long : un titre, une phrase d'aide, ses champs.
// Sur ordinateur, le titre et l'aide à gauche, les champs à droite.
export function FormSection({ title, hint, children }: { title: string; hint?: ReactNode; children: ReactNode }) {
  const id = useId()
  return (
    <fieldset className="ui-fsec" aria-labelledby={id}>
      <div className="ui-fsec-h">
        <h3 className="ui-fsec-t" id={id}>
          {title}
        </h3>
        {hint && <p className="ui-hint">{hint}</p>}
      </div>
      <div className="ui-fsec-b">{children}</div>
    </fieldset>
  )
}

// En tête du formulaire, après un envoi refusé : combien de champs sont à
// revoir, chacun en lien vers son champ. Chaque erreur reste AUSSI sous son
// champ. `labels` traduit la clé (`amountCents`) en libellé (« Montant »).
//
// À chaque envoi refusé, l'écran revient au résumé et le focus s'y pose ;
// jamais pendant qu'on corrige. Le champ se retrouve par le message affiché
// dessous (puis par `name`) ; `fieldIds` le dit pour un champ fait à la main.
// Remplace `finance/shared/form_errors`.
export function FormErrors({
  errors,
  labels = {},
  fieldIds = {},
}: {
  errors: Record<string, string | undefined>
  labels?: Record<string, string>
  fieldIds?: Record<string, string>
}) {
  const box = useRef<HTMLDivElement>(null)
  const submitted = useRef(false)
  const before = useRef(0)
  const [targets, setTargets] = useState<Record<string, string>>({})
  const entries = Object.entries(errors).filter((entry): entry is [string, string] => Boolean(entry[1]))
  const signature = entries.map((entry) => entry.join('=')).join('|')

  useEffect(() => {
    const mark = () => (submitted.current = true)
    document.addEventListener('submit', mark, true)
    return () => document.removeEventListener('submit', mark, true)
  }, [])

  useLayoutEffect(() => {
    const found: Record<string, string> = {}
    entries.forEach(([key, message]) => {
      const id = fieldIds[shortKey(key)] ?? fieldIds[key] ?? findField(box.current, key, message)
      if (id) found[key] = id
    })
    setTargets(found)
  }, [signature])

  useEffect(() => {
    const refused = entries.length > 0 && (submitted.current || before.current === 0)
    before.current = entries.length
    if (!refused) return
    submitted.current = false
    box.current?.focus({ preventScroll: true })
    box.current?.scrollIntoView?.({ block: 'center' })
  }, [errors])

  if (entries.length === 0) return null
  return (
    <div className="ui-ferrs" role="alert" tabIndex={-1} ref={box}>
      <p className="ui-ferrs-t">
        {entries.length === 1 ? 'Un champ est à revoir' : `${entries.length} champs sont à revoir`}
      </p>
      <ul>
        {entries.map(([key, message]) => {
          const name = labels[shortKey(key)] ?? labels[key] ?? shortKey(key)
          const id = targets[key]
          return (
            <li key={key}>
              {id ? (
                <a
                  href={`#${id}`}
                  onClick={(event) => {
                    event.preventDefault()
                    const field = document.getElementById(id)
                    field?.focus({ preventScroll: true })
                    field?.scrollIntoView?.({ block: 'center' })
                  }}
                >
                  {name}
                </a>
              ) : (
                <b>{name}</b>
              )}{' '}
              : {message}
            </li>
          )
        })}
      </ul>
    </div>
  )
}

const shortKey = (key: string) => key.split('.').pop() ?? key

// Le champ d'une erreur : celui dont le texte d'aide EST ce message.
function findField(box: HTMLElement | null, key: string, message: string): string | undefined {
  const root = box?.closest('form') ?? document
  const invalid = Array.from(root.querySelectorAll<HTMLElement>('[aria-invalid="true"][id]'))
  const told = invalid.find((field) => document.getElementById(field.getAttribute('aria-describedby') ?? '')?.textContent === message)
  if (told) return told.id
  const name = shortKey(key)
  const snake = name.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`)
  const named = Array.from(root.querySelectorAll<HTMLInputElement>('[name][id]')).find((field) =>
    [name, snake].some((wanted) => field.name === wanted || field.name.endsWith(`[${wanted}]`)),
  )
  return named?.id
}
