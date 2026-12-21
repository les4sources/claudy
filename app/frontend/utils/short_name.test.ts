import { describe, expect, it } from 'vitest'

import { shortName } from './short_name'

const list = (...names: string[]) => names.map((name) => ({ name }))
const all = (...names: string[]) => list(...names).map((person) => shortName(person, list(...names)))

describe('shortName', () => {
  it('garde le prénom seul', () => {
    expect(all('Noé Lambert', 'Marie-Claire Dubois', 'Malau')).toEqual(['Noé', 'Marie-Claire', 'Malau'])
  })

  it('ajoute l’initiale du nom aux prénoms en double, sans casse ni accents', () => {
    expect(all('Zoé Lemaire', 'Zoe Petit', 'Inès Renard')).toEqual(['Zoé L.', 'Zoe P.', 'Inès'])
    expect(all('Camille', 'Camille Dufour')).toEqual(['Camille', 'Camille D.'])
  })

  it('écrit le nom entier quand l’initiale ne suffit pas', () => {
    expect(all('Camille Dufour', 'Camille Dubois')).toEqual(['Camille Dufour', 'Camille Dubois'])
  })

  it('garde entière une fiche qui réunit deux personnes', () => {
    expect(all('Romane et Thomas', 'Romane Petit')).toEqual(['Romane et Thomas', 'Romane P.'])
  })
})
