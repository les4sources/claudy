import { describe, expect, it } from 'vitest'

import { analyseSheet, buildImport, detectType, guessHeaderRow, splitPeople } from './detect'

// Le début du fichier « Transmission Mag et Seb.ods » de Michael.
const rows = [
  ['Ce document se veut être une base de transmission d’informations entre Mag et Seb et le reste du collectif.'],
  ['Il est à compléter par tous les sourciers.'],
  ['Service/pôle', 'thématique', 'taches', 'suivi actuel', 'périodicité', 'Nom contacts', 'tél contacts', 'mail contacts', 'coût', 'doc procédure', 'remarques', 'Dossier synology', 'suivi sourcier', 'outils'],
  ['microferme', 'poules', 'gestion des poules', 'Mag'],
  ['technique', 'chaufferie', 'gestion des plaquettes', 'Seb'],
  ['technique', 'chaufferie', 'gestion des pannes', 'Seb', '', 'Aquatech'],
  ['technique', 'pâtures', 'hersage pâtures est/ouest', 'Mag'],
  ['technique', 'électricité', 'gestion des pannes des détecteurs', 'Seb'],
  ['technique', 'Avant', 'gestion carburant', 'Seb'],
  ['technique', 'abris', 'placer des portes métalliques', 'Mag et Seb'],
  ['accueil', 'mobilier', 'quid des meubles divers', 'Mag et Seb'],
]

describe('import d’un fichier', () => {
  it('trouve la ligne des titres sous les lignes d’introduction', () => {
    expect(guessHeaderRow(rows)).toBe(2)
  })

  it('devine le type de chaque colonne du fichier de passation', () => {
    const analysis = analyseSheet(rows, 2, new Set(['mag', 'seb']))
    expect(analysis.description).toBe(
      'Ce document se veut être une base de transmission d’informations entre Mag et Seb et le reste du collectif.\nIl est à compléter par tous les sourciers.',
    )
    expect(analysis.columns.map((column) => [column.name, column.type])).toEqual([
      ['Service/pôle', 'select'],
      ['Thématique', 'text'],
      ['Taches', 'long'],
      ['Suivi actuel', 'person'],
      ['Périodicité', 'select'],
      ['Nom contacts', 'text'],
      ['Tél contacts', 'phone'],
      ['Mail contacts', 'email'],
      ['Coût', 'money'],
      ['Doc procédure', 'link'],
      ['Remarques', 'long'],
      ['Dossier synology', 'folder'],
      ['Suivi sourcier', 'person'],
      ['Outils', 'text'],
    ])
    expect(analysis.data).toHaveLength(8)
  })

  it('reconnaît une colonne de prénoms sans indice dans son titre', () => {
    expect(detectType('Équipe', ['Mag', 'Seb', 'Mag et Seb'], new Set(['mag', 'seb']))).toBe('person')
    expect(detectType('Équipe', ['Mag', 'Pierre'], new Set(['mag', 'seb']))).toBe('text')
  })

  it('sépare les personnes', () => {
    expect(splitPeople('Mag et Seb')).toEqual(['Mag', 'Seb'])
    expect(splitPeople('Mag, Seb & Béné')).toEqual(['Mag', 'Seb', 'Béné'])
  })

  it('prépare les colonnes retenues, leurs options et leurs lignes', () => {
    const analysis = analyseSheet(rows, 2)
    const choices = analysis.columns.map((column) => ({ index: column.index, type: column.type, keep: column.index < 4 }))
    const built = buildImport(analysis, choices)
    expect(built.columns.map((column) => column.name)).toEqual(['Service/pôle', 'Thématique', 'Taches', 'Suivi actuel'])
    expect(built.columns[0].options.map((option) => option.label)).toEqual(['microferme', 'technique', 'accueil'])
    expect(built.rows[7].values).toEqual({
      [built.columns[0].id]: 'accueil',
      [built.columns[1].id]: 'mobilier',
      [built.columns[2].id]: 'quid des meubles divers',
      [built.columns[3].id]: 'Mag et Seb',
    })
  })

  it('reprend une colonne existante du même nom à l’import dans un tableau', () => {
    const analysis = analyseSheet(rows, 2)
    const existing = { id: 'abc123', name: 'service/Pôle', type: 'text' as const, options: [], width: 170 }
    const built = buildImport(analysis, [{ index: 0, type: 'select', keep: true }], [existing])
    expect(built.columns).toEqual([existing])
    expect(built.rows[0].values).toEqual({ abc123: 'microferme' })
  })
})
