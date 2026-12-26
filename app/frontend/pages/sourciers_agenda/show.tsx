// L'agenda des Sourciers (Michael, 2026-12-22) : un planning mural de trois mois
// à partir du mois en cours. Les congés teintent la date, les périodes courent
// en filet, les moments d'un jour sont pleins, le cycle longe le mois.
// Rendu par `SourciersAgendaController#show` (`Agenda::QuarterProps`).
import { Head } from '@inertiajs/react'

import type { QuarterProps } from '../../components/agenda/quarter_types'
import { QuarterMonth } from '../../components/agenda/QuarterMonth'
import { Button, PageHeader, Segmented } from '../../components/ui'

export default function Show({ title, jump, months, add }: QuarterProps) {
  return (
    <>
      <Head title={`Agenda des Sourciers · ${title}`} />
      <PageHeader
        dense
        title={title}
        actions={
          <>
            <Segmented dense label="Aller au trimestre" items={jump} />
            {add && (
              <span className="ui-only-m">
                <Button small href={add.newUrl}>
                  Nouveau
                </Button>
              </span>
            )}
          </>
        }
      />
      <div className="ui-quarter">
        {months.map((month) => (
          <QuarterMonth key={month.id} month={month} add={add} />
        ))}
      </div>
    </>
  )
}
