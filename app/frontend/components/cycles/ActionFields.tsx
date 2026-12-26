// Les champs d'une action, à l'ajout comme à la modification. On tape la durée
// d'UNE fois et combien de fois ; le total se calcule sous les yeux.
import type { ReactNode } from 'react'

import { hours, readHours } from '../../utils/hours'
import { SearchableSelect, TextField, type SelectOption } from '../ui'

export type ActionData = { label: string; category: string; teamId: string; unitHours: string; occurrences: string }
export type Choices = { categories: SelectOption[]; teams: SelectOption[] }

export const actionParams = ({ label, category, teamId, unitHours, occurrences }: ActionData) => ({
  label: label.trim(),
  category,
  team_id: teamId,
  unit_hours: unitHours.trim() === '' ? '' : (readHours(unitHours) ?? ''),
  occurrences: Number(occurrences) || 1,
})

export function checkAction(data: ActionData): Partial<Record<keyof ActionData, string>> {
  const errors: Partial<Record<keyof ActionData, string>> = {}
  if (!data.label.trim()) errors.label = 'Écris ce qu’il y a à faire.'
  if (readHours(data.unitHours) === null) errors.unitHours = 'Une durée, comme 1,5.'
  if (!/^[1-9]\d*$/.test(data.occurrences.trim())) errors.occurrences = 'Au moins 1.'
  return errors
}

export function ActionFields({
  data,
  errors,
  set,
  choices,
  children,
}: {
  data: ActionData
  errors: Partial<Record<keyof ActionData, string>>
  set: (field: keyof ActionData, value: string) => void
  choices: Choices
  children?: ReactNode
}) {
  const unit = readHours(data.unitHours) ?? 0
  const times = Number(data.occurrences) || 1
  return (
    <>
      <TextField label="Qu’y a-t-il à faire ?" autoComplete="off" value={data.label} error={errors.label} onChange={(event) => set('label', event.target.value)} />
      <div className="cy-fields">
        <SearchableSelect label="Catégorie" options={choices.categories} value={data.category} onChange={(value) => value && set('category', value)} />
        <SearchableSelect label="Pôle (facultatif)" clearable placeholder="Chercher un pôle…" options={choices.teams} value={data.teamId} onChange={(value) => set('teamId', value)} />
        <TextField label="Heures par fois" inputMode="decimal" autoComplete="off" value={data.unitHours} error={errors.unitHours} onChange={(event) => set('unitHours', event.target.value)} />
        <TextField
          label="Combien de fois"
          inputMode="numeric"
          autoComplete="off"
          value={data.occurrences}
          error={errors.occurrences}
          hint={unit > 0 && times > 1 ? `Soit ${hours(unit * times)} en tout` : undefined}
          onChange={(event) => set('occurrences', event.target.value)}
        />
      </div>
      {children}
    </>
  )
}
