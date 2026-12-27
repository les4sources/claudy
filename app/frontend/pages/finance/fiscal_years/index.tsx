// LES EXERCICES : ce qui est ouvert, ce qui est clôturé, et le chemin vers la
// clôture. Rendu par `Finance::FiscalYearsController#index`.
import { Head, Link, useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { EntityFilter } from '../../../components/finance/Books'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Button, Dialog, Empty, PageHeader, Status, Table, TextField, type Column, type Segment } from '../../../components/ui'
import { keep } from '../../../utils/visits'

type Year = {
  id: number
  label: string
  entityName: string
  startsOn: string
  endsOn: string
  closed: boolean
  statusLabel: string
  entries: number
  urls: { annualAccounts: string; edit: string | null; closing: string | null; reopen: string | null; destroy: string | null }
}

export type Props = { guide: GuideProps; entities: Segment[]; entityName: string | null; years: Year[]; newUrl: string }

export default function Index({ guide, entities, entityName, years, newUrl }: Props) {
  const [reopening, setReopening] = useState<Year | null>(null)
  return (
    <>
      <Head title="Exercices comptables" />
      <PageHeader
        dense
        title="Exercices comptables"
        phrase="Une année de comptes, ouverte puis clôturée."
        actions={
          <Link className="ui-btn ui-btn-p" href={newUrl}>
            Nouvel exercice
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <p className="ui-body">
          Clôturer un exercice affecte son résultat au résultat reporté, rend ses écritures définitives (elles ne se corrigent plus que par contre-passation) et pose l’à-nouveau de
          l’exercice suivant. On clôture dans l’ordre, et seul le dernier exercice clôturé d’une structure peut se rouvrir, motif à l’appui.
        </p>
        <EntityFilter entities={entities} />
        <section className="ui-card ui-list-card" aria-label="Les exercices">
          <Table
            caption="Les exercices comptables"
            columns={columns(setReopening)}
            rows={years}
            rowKey={(year) => year.id}
            empty={<Empty title={entityName ? `Aucun exercice pour ${entityName}` : 'Aucun exercice'}>Sans exercice, aucune écriture ne peut se passer.</Empty>}
          />
        </section>
      </div>
      {reopening?.urls.reopen && <ReopenDialog key={reopening.id} year={reopening} url={reopening.urls.reopen} onClose={() => setReopening(null)} />}
    </>
  )
}

const columns = (reopen: (year: Year) => void): Column<Year>[] => [
  { key: 'entity', label: 'Structure', render: (year) => <b>{year.entityName}</b> },
  { key: 'period', label: 'Période', render: (year) => `du ${year.startsOn} au ${year.endsOn}` },
  { key: 'status', label: 'Statut', mobile: 'bare', render: (year) => <Status kind={year.closed ? 'off' : 'ok'} label={year.statusLabel} /> },
  { key: 'entries', label: 'Écritures', align: 'right', render: (year) => year.entries },
  {
    key: 'actions',
    label: 'Gestes',
    align: 'right',
    actions: true,
    render: (year) => (
      <div className="ui-bk-gestures is-line">
        {year.urls.destroy && (
          <ActionButton
            small
            variant="ghost"
            href={year.urls.destroy}
            method="delete"
            confirm={{ title: `Supprimer l’exercice ${year.label} ?`, text: `${year.entityName} : il ne porte aucune écriture.`, confirmLabel: 'Supprimer', danger: true }}
          >
            Supprimer
          </ActionButton>
        )}
        {year.urls.edit && (
          <Link className="ui-btn ui-btn-s ui-btn-g" href={year.urls.edit}>
            Modifier
          </Link>
        )}
        <Button small variant="ghost" href={year.urls.annualAccounts}>
          Comptes annuels
        </Button>
        {year.urls.closing && (
          <Link className="ui-btn ui-btn-s" href={year.urls.closing}>
            Clôturer
          </Link>
        )}
        {year.urls.reopen && (
          <Button small onClick={() => reopen(year)}>
            Rouvrir
          </Button>
        )}
      </div>
    ),
  },
]

function ReopenDialog({ year, url, onClose }: { year: Year; url: string; onClose: () => void }) {
  const form = useForm({ reason: '' })
  const [missing, setMissing] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.reason.trim()) return setMissing(true)
    form.post(url, { ...keep, onSuccess: onClose })
  }

  return (
    <Dialog open title={`Rouvrir l’exercice ${year.label} ?`} over={year.entityName} onClose={onClose} dirty={form.isDirty}>
      <form className="ui-form" onSubmit={submit} noValidate>
        <p className="ui-body">L’affectation du résultat et l’à-nouveau de l’exercice suivant seront contre-passés.</p>
        <TextField
          label="Motif de la réouverture"
          required
          value={form.data.reason}
          placeholder="Une facture oubliée"
          error={missing ? 'Écris pourquoi : le motif reste dans l’historique.' : undefined}
          onChange={(event) => {
            setMissing(false)
            form.setData('reason', event.target.value)
          }}
        />
        <div className="ui-form-act">
          <Button type="submit" variant="danger" loading={form.processing}>
            Rouvrir
          </Button>
          <Button variant="ghost" onClick={onClose}>
            Annuler
          </Button>
        </div>
      </form>
    </Dialog>
  )
}
