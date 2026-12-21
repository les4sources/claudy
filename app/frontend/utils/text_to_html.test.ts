import { describe, expect, it } from 'vitest'

import { textToHtml } from './text_to_html'

describe('textToHtml', () => {
  it('garde les retours à la ligne', () => {
    expect(textToHtml('- pain\n- beurre')).toBe('<p>- pain<br>- beurre</p>')
    expect(textToHtml('un\r\ndeux')).toBe('<p>un<br>deux</p>')
  })

  it('ouvre un paragraphe à chaque ligne vide', () => {
    expect(textToHtml('Bonjour\n\n \nÀ demain\n')).toBe('<p>Bonjour</p><p>À demain</p>')
  })

  it('laisse le HTML tapé à l’état de texte', () => {
    expect(textToHtml('<b>5 & 6</b>')).toBe('<p>&lt;b&gt;5 &amp; 6&lt;/b&gt;</p>')
    expect(textToHtml('  \n ')).toBe('')
  })
})
