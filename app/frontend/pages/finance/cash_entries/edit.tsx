// Corriger un mouvement de trésorerie (`Finance::CashEntriesController#edit`).
import { CashEntryForm, type CashEntryFormProps } from '../../../components/finance/CashEntryForm'

export default function Edit(props: CashEntryFormProps) {
  return <CashEntryForm title="Modifier la ligne" isNew={false} {...props} />
}
