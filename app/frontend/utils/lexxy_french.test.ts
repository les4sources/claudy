import { describe, expect, it } from 'vitest'

// Le code de Lexxy tel qu'installé, en texte.
import source from '../../../node_modules/@37signals/lexxy/dist/lexxy.esm.js?raw'
import { FRENCH, speakFrench, toFrench } from './lexxy_french'

const toolbar = source.slice(source.indexOf('static get defaultTemplate()'), source.indexOf('class ToolbarDropdown'))

describe('Lexxy en français', () => {
  it('connaît tous les libellés de la barre d’outils de la version installée', () => {
    const labels = [
      ...[...toolbar.matchAll(/(?:title|aria-label|placeholder)="([^"$]+)"/g)].map((match) => match[1]),
      ...[...toolbar.matchAll(/>([A-Z][^<>${}]+)<\/(?:span|button)>/g)].map((match) => match[1]),
      ...[...source.matchAll(/\{ label: "([^"]+)", name: "heading-/g)].map((match) => match[1]),
    ]
    expect(labels.length).toBeGreaterThan(25)
    expect(labels.filter((label) => !Object.hasOwn(FRENCH, label))).toEqual([])
  })

  it('accorde les nombres de lignes et de colonnes', () => {
    expect(['1 row', '3 rows', '1 column', '2 columns'].map(toFrench)).toEqual(['1 ligne', '3 lignes', '1 colonne', '2 colonnes'])
  })

  it('traduit les commandes, aussi celles ajoutées après coup, jamais le texte écrit', async () => {
    const editor = document.createElement('div')
    editor.innerHTML =
      '<lexxy-toolbar><button title="Bold"><svg></svg> <span>Normal</span></button></lexxy-toolbar><div contenteditable><p>Bold</p><p title="Link">Remove row</p></div>'
    speakFrench(editor)
    expect(editor.querySelector('button')?.title).toBe('Gras')

    editor.insertAdjacentHTML('beforeend', '<lexxy-table-tools><summary>2 rows</summary></lexxy-table-tools>')
    await new Promise((done) => setTimeout(done))
    const count = editor.querySelector('summary') as HTMLElement
    expect(count.textContent).toBe('2 lignes')
    count.textContent = '3 rows'
    await new Promise((done) => setTimeout(done))
    expect(count.textContent).toBe('3 lignes')

    expect(editor.querySelector('[contenteditable]')?.innerHTML).toBe('<p>Bold</p><p title="Link">Remove row</p>')
  })
})
