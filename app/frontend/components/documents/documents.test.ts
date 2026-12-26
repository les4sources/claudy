import { describe, expect, it } from 'vitest'

import { marks } from './Highlight'
import { choices } from './tree'
import type { FolderNode } from './types'

const found = (text: string, query: string) =>
  marks(text, query)
    .filter((part) => part.found)
    .map((part) => part.text)

describe('Les mots cherchés, surlignés dans un nom', () => {
  it('sans casse ni accents, et le nom reste entier', () => {
    expect(found('Procès-verbal AG 2026.pdf', 'proces VERBAL')).toEqual(['Procès', 'verbal'])
    expect(
      marks('Procès-verbal', 'verb')
        .map((part) => part.text)
        .join(''),
    ).toBe('Procès-verbal')
  })

  it('un nom venu d’un Mac (accents décomposés) se surligne au bon endroit', () => {
    expect(found('Procès-verbal'.normalize('NFD'), 'cès')).toEqual(['cès'])
  })

  it('rien à surligner sans recherche', () => {
    expect(found('Statuts', ' ')).toEqual([])
  })
})

describe('« Déplacer vers… »', () => {
  const node = (id: number, name: string, children: FolderNode[] = []): FolderNode => ({ id, name, url: `/documents/dossiers/${id}`, count: 0, children })
  const tree = [node(1, 'Administratif', [node(2, 'Contrats')]), node(3, 'Statuts')]

  it('propose la racine, puis chaque dossier avec son chemin', () => {
    expect(choices(tree, []).map((row) => row.label)).toEqual(['Documents (racine)', 'Administratif', 'Administratif › Contrats', 'Statuts'])
  })

  it('ne propose ni le dossier déplacé ni ce qu’il contient', () => {
    expect(choices(tree, [1]).map((row) => row.value)).toEqual(['root', '3'])
  })
})
