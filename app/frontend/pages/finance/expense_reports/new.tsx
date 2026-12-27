// ENCODER une note de frais ou de mission. Ouverte à tout membre, pas seulement
// à la compta (Michael, 2026-11-12) : hors Comptabilité, pas d'aide de l'écran.
// Rendu par `Finance::ExpenseReportsController#new`.
import { ReportScreen, type ReportScreenProps } from '../../../components/finance/ReportScreen'

export default function New(props: ReportScreenProps) {
  const { report } = props
  return (
    <ReportScreen
      {...props}
      title={report.mileage ? 'Nouvelle note de mission' : 'Nouvelle note de frais'}
      phrase={report.mileage ? 'Des kilomètres parcourus pour la maison.' : 'De l’argent que quelqu’un a avancé pour la maison.'}
      extra={{ kind: report.kind }}
    />
  )
}
