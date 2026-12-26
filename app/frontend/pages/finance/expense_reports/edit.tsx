// CORRIGER une note encore enregistrée. Rendu par
// `Finance::ExpenseReportsController#edit`.
import { ReportScreen, type ReportScreenProps } from '../../../components/finance/ReportScreen'

export default function Edit(props: ReportScreenProps) {
  return <ReportScreen {...props} title={`Modifier : ${props.report.title}`} phrase="Tout se corrige tant qu’elle n’est pas passée en traitement." />
}
