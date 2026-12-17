// « Sans casse ni accents », comme les listes cherchables du reste de Claudy.
export function fold(text: string): string {
  return text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()
}
