export type HarvestWindow = { part: string; months: number[] }

export type PlantRef = {
  id: number
  name: string
  number: string | null
  // Son point sur la carte, ou sa fiche ouverte si elle n'est pas placée.
  url: string
  placed: boolean
  dead: boolean
  thumbUrl: string | null
  stratum: string | null
  health: string | null
}
