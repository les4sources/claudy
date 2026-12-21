import { render } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { Row } from './Rows'

describe('Les quatre familles', () => {
  it('teinte le pictogramme selon ce dont parle la ligne', () => {
    render(<Row icon="utensils" title="Repas du samedi" />)
    expect(document.querySelector('.ui-row-ico')?.classList.contains('ui-fam-table')).toBe(true)
  })

  it('laisse neutre ce qui n’est d’aucune famille', () => {
    render(<Row icon="users" title="Rassemblement" />)
    expect(document.querySelector('.ui-row-ico')?.className).toBe('ui-row-ico')
  })
})
