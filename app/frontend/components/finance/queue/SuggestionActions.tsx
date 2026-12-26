import type { VisitOptions } from '@inertiajs/core'
import { useState } from 'react'

import { ActionButton, SearchableSelect, type SelectOption } from '../../ui'
import type { Suggestion } from './types'

// Accepter ou refuser une proposition, sur la ligne de la file et dans la
// revue. Vers le compte artisanat, accepter demande À QUI revient le virement,
// prérempli par le mot-clé de la communication.
export function SuggestionActions({
  suggestion,
  consignors,
  visit,
}: {
  suggestion: Suggestion
  consignors: SelectOption[]
  visit?: Omit<VisitOptions, 'method' | 'data'>
}) {
  const [consignorId, setConsignorId] = useState(suggestion.consignorId ?? '')
  const asks = suggestion.consignorId !== null
  return (
    <span className="ui-bk-gestures">
      {asks && <SearchableSelect label="Artisan" clearable options={consignors} value={consignorId} placeholder="Aucun" onChange={setConsignorId} />}
      <ActionButton small variant="primary" method="patch" href={suggestion.url} data={{ decision: 'accept', ...(asks && { consignor_id: consignorId }) }} visit={visit}>
        Accepter
      </ActionButton>
      <ActionButton small variant="ghost" method="patch" href={suggestion.url} data={{ decision: 'reject' }} visit={visit}>
        Refuser
      </ActionButton>
    </span>
  )
}
