import type { IconName } from './glyphs'

// De quoi parle une ligne ou une étiquette : les quatre familles de Claudy,
// dans des teintes tirées de la marque (2026-12-21). Une famille n'est jamais un
// ÉTAT : ses teintes ne sont pas celles de `Status`, et le pictogramme ou le mot
// dit la même chose sans la couleur.
export type Family = 'stay' | 'table' | 'activity' | 'money'

const FAMILY_OF: Partial<Record<IconName, Family>> = {
  bed: 'stay',
  tent: 'stay',
  room: 'stay',
  linen: 'stay',
  in: 'stay',
  out: 'stay',
  utensils: 'table',
  chef: 'table',
  compass: 'activity',
  receipt: 'money',
  wallet: 'money',
  gift: 'money',
}

// Les autres pictogrammes (agenda, personnes, messages…) restent neutres.
export function familyOf(icon: IconName): Family | undefined {
  return FAMILY_OF[icon]
}
