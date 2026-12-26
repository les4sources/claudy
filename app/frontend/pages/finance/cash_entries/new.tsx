// Encoder un mouvement de trésorerie à la main (`Finance::CashEntriesController#new`).
import { CashEntryForm, type CashEntryFormProps } from '../../../components/finance/CashEntryForm'

export default function New(props: CashEntryFormProps) {
  return <CashEntryForm title="Nouvelle ligne de trésorerie" isNew {...props} />
}
