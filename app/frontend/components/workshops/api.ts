import { formStorage } from '../retreats/api'
import type { ContactFields, StayChoices } from './types'

export const FORM_PATH = '/reservation/stage'
export const STEP_LABELS = ['Ton stage', 'Le lieu', 'Coordonnées']
export const storage = formStorage<StayChoices, ContactFields>('stage')
