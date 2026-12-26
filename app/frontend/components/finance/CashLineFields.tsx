import { DateField, MoneyField, SearchableSelect, TextField, type SelectOption } from '../ui'

export type Motif = SelectOption & { direction: 'in' | 'out' | 'both'; active: boolean }
export type CashLine = { entryDate: string; amount: string; motifId: string; label: string; notes: string }

// Ce que Rails lit (`cash_line[…]`), pour la saisie comme pour la correction.
export const cashLineParams = (line: CashLine, amount: string) => ({
  entry_date: line.entryDate,
  amount,
  cash_motif_id: line.motifId,
  label: line.label,
  notes: line.notes,
})

// Les champs d'une ligne de caisse. Le sens vient du motif : pas de signe à taper.
export function CashLineFields({ line, motifs, onChange }: { line: CashLine; motifs: Motif[]; onChange: (change: Partial<CashLine>) => void }) {
  return (
    <>
      <DateField label="Date" required value={line.entryDate} onChange={(event) => onChange({ entryDate: event.target.value })} />
      <MoneyField label="Montant" required placeholder="0,00" value={line.amount} onChange={(event) => onChange({ amount: event.target.value })} />
      <SearchableSelect label="Motif" required options={motifs} value={line.motifId} placeholder="Chercher un motif…" onChange={(motifId) => onChange({ motifId })} />
      <TextField
        label="Libellé"
        required
        placeholder="Recette du bar, chèques ALE…"
        value={line.label}
        onChange={(event) => onChange({ label: event.target.value })}
      />
      <TextField label="Note" placeholder="Ce qu’on écrirait dans la marge" value={line.notes} onChange={(event) => onChange({ notes: event.target.value })} />
    </>
  )
}
